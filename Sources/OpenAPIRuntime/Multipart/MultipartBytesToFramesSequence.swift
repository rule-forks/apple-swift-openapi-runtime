// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftOpenAPIGenerator open source project
//
// Copyright (c) 2023 Apple Inc. and the SwiftOpenAPIGenerator project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of SwiftOpenAPIGenerator project authors
//
// SPDX-License-Identifier: Apache-2.0
//
// ===----------------------------------------------------------------------===//

// Changed by rule-forks from the original. The changes are in the history of this repository.

import HTTPTypes

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

struct MultipartBytesToFramesSequence<Upstream: AsyncSequence & Sendable>: Sendable
where Upstream.Element == ArraySlice<UInt8> {

    var upstream: Upstream

    var boundary: String
}

extension MultipartBytesToFramesSequence: AsyncSequence {

    typealias Element = MultipartFrame

    func makeAsyncIterator() -> Iterator<Upstream.AsyncIterator> {
        Iterator(upstream: upstream.makeAsyncIterator(), boundary: boundary)
    }

    struct Iterator<UpstreamIterator: AsyncIteratorProtocol>: AsyncIteratorProtocol
    where UpstreamIterator.Element == ArraySlice<UInt8> {
        private var upstream: UpstreamIterator

        private var parser: MultipartParser
        init(upstream: UpstreamIterator, boundary: String) {
            self.upstream = upstream
            self.parser = .init(boundary: boundary)
        }

        @concurrent mutating func next() async throws -> MultipartFrame? { try await parser.next { @concurrent in try await upstream.next() } }
    }
}

struct MultipartParser {

    private var stateMachine: StateMachine

    init(boundary: String) { self.stateMachine = .init(boundary: boundary) }
}

extension MultipartParser {

    struct ParserError: Swift.Error, CustomStringConvertible, LocalizedError {

        let error: MultipartParser.StateMachine.ActionError

        var description: String {
            switch error {
            case .invalidInitialBoundary: return "Invalid initial boundary."
            case .invalidCRLFAtStartOfHeaderField: return "Invalid CRLF at the start of a header field."
            case .missingColonAfterHeaderName: return "Missing colon after header field name."
            case .invalidCharactersInHeaderFieldName: return "Invalid characters in a header field name."
            case .incompleteMultipartMessage: return "Incomplete multipart message."
            case .receivedChunkWhenFinished: return "Received a chunk after being finished."
            }
        }

        var errorDescription: String? { description }
    }
}

extension MultipartParser {

    struct StateMachine {

        enum State: Hashable {

            case parsingInitialBoundary([UInt8])

            enum PartState: Hashable {

                case parsingHeaderFields(HTTPFields)

                case parsingBody
            }

            case parsingPart([UInt8], PartState)

            case finished

            case mutating
        }

        private(set) var state: State

        private let boundary: ArraySlice<UInt8>

        private let dashDashBoundary: ArraySlice<UInt8>

        private let crlfDashDashBoundary: ArraySlice<UInt8>

        init(boundary: String) {
            self.state = .parsingInitialBoundary([])
            self.boundary = ArraySlice(boundary.utf8)
            self.dashDashBoundary = ASCII.dashes + self.boundary
            self.crlfDashDashBoundary = ASCII.crlf + dashDashBoundary
        }

        enum ActionError: Hashable {

            case invalidInitialBoundary

            case invalidCRLFAtStartOfHeaderField

            case invalidCharactersInHeaderFieldName

            case missingColonAfterHeaderName

            case receivedChunkWhenFinished

            case incompleteMultipartMessage
        }

        enum ReadNextPartAction: Hashable {

            case none

            case emitError(ActionError)

            case returnNil

            case emitHeaderFields(HTTPFields)

            case emitBodyChunk(ArraySlice<UInt8>)

            case needsMore
        }

        mutating func readNextPart() -> ReadNextPartAction {
            switch state {
            case .mutating: preconditionFailure("Invalid state: \(state)")
            case .finished: return .returnNil

            case .parsingInitialBoundary(var buffer):
                state = .mutating
                switch buffer.firstIndexAfterPrefix(dashDashBoundary) {
                case .index(let index):
                    buffer.removeSubrange(buffer.startIndex..<index)
                    state = .parsingPart(buffer, .parsingHeaderFields(.init()))
                    return .none

                case .reachedEndOfSelf:
                    state = .parsingInitialBoundary(buffer)
                    return .needsMore

                case .unexpectedPrefix:
                    state = .finished
                    return .emitError(.invalidInitialBoundary)
                }

            case .parsingPart(var buffer, let partState):
                state = .mutating
                switch partState {
                case .parsingHeaderFields(var headerFields):
                    switch buffer.firstIndexAfterPrefix(ASCII.dashes) {
                    case .index(let index):
                        state = .finished
                        buffer.removeSubrange(..<index)
                        return .returnNil

                    case .reachedEndOfSelf:
                        state = .parsingPart(buffer, .parsingHeaderFields(headerFields))
                        return .needsMore

                    case .unexpectedPrefix: break
                    }
                    let indexAfterFirstCRLF: Array<UInt8>.Index
                    switch buffer.firstIndexAfterPrefix(ASCII.crlf) {
                    case .index(let index): indexAfterFirstCRLF = index

                    case .reachedEndOfSelf:
                        state = .parsingPart(buffer, .parsingHeaderFields(headerFields))
                        return .needsMore

                    case .unexpectedPrefix:
                        state = .finished
                        return .emitError(.invalidCRLFAtStartOfHeaderField)
                    }
                    switch buffer[indexAfterFirstCRLF...].firstIndexAfterPrefix(ASCII.crlf) {
                    case .index(let index):
                        buffer.removeSubrange(buffer.startIndex..<index)
                        state = .parsingPart(buffer, .parsingBody)
                        return .emitHeaderFields(headerFields)

                    case .reachedEndOfSelf:
                        state = .parsingPart(buffer, .parsingHeaderFields(headerFields))
                        return .needsMore

                    case .unexpectedPrefix: break
                    }
                    let startHeaderNameIndex = indexAfterFirstCRLF
                    guard
                        let endHeaderNameIndex = buffer[startHeaderNameIndex...]
                            .firstIndex(where: { !ASCII.isValidHeaderFieldNameByte($0) })
                    else {
                        state = .parsingPart(buffer, .parsingHeaderFields(headerFields))
                        return .needsMore
                    }
                    let startHeaderValueWithWhitespaceIndex: Array<UInt8>.Index
                    switch buffer[endHeaderNameIndex...].firstIndexAfterPrefix([ASCII.colon]) {
                    case .index(let index): startHeaderValueWithWhitespaceIndex = index

                    case .reachedEndOfSelf:
                        state = .parsingPart(buffer, .parsingHeaderFields(headerFields))
                        return .needsMore

                    case .unexpectedPrefix:
                        state = .finished
                        return .emitError(.missingColonAfterHeaderName)
                    }
                    guard
                        let startHeaderValueIndex = buffer[startHeaderValueWithWhitespaceIndex...]
                            .firstIndex(where: { !ASCII.optionalWhitespace.contains($0) })
                    else {
                        state = .parsingPart(buffer, .parsingHeaderFields(headerFields))
                        return .needsMore
                    }

                    guard
                        let endHeaderValueWithWhitespaceRange = buffer[startHeaderValueIndex...]
                            .firstRange(of: ASCII.crlf)
                    else {
                        state = .parsingPart(buffer, .parsingHeaderFields(headerFields))
                        return .needsMore
                    }
                    let headerFieldValueBytes = buffer[
                        startHeaderValueIndex..<endHeaderValueWithWhitespaceRange.lowerBound
                    ]
                    .reversed().drop(while: { ASCII.optionalWhitespace.contains($0) }).reversed()
                    guard
                        let headerFieldName = HTTPField.Name(
                            String(decoding: buffer[startHeaderNameIndex..<endHeaderNameIndex], as: UTF8.self)
                        )
                    else {
                        state = .finished
                        return .emitError(.invalidCharactersInHeaderFieldName)
                    }
                    let headerFieldValue = String(decoding: headerFieldValueBytes, as: UTF8.self)
                    let headerField = HTTPField(name: headerFieldName, value: headerFieldValue)
                    headerFields.append(headerField)
                    buffer.removeSubrange(buffer.startIndex..<endHeaderValueWithWhitespaceRange.lowerBound)

                    state = .parsingPart(buffer, .parsingHeaderFields(headerFields))
                    return .none

                case .parsingBody:
                    switch buffer.longestMatch(crlfDashDashBoundary) {
                    case .noMatch:
                        let bodyChunk = buffer[...]
                        buffer.removeAll(keepingCapacity: true)
                        state = .parsingPart(buffer, .parsingBody)
                        return bodyChunk.isEmpty ? .needsMore : .emitBodyChunk(bodyChunk)

                    case .prefixMatch(let fromIndex):
                        let bodyChunk = buffer[..<fromIndex]
                        buffer.removeSubrange(..<fromIndex)
                        state = .parsingPart(buffer, .parsingBody)
                        return bodyChunk.isEmpty ? .needsMore : .emitBodyChunk(bodyChunk)

                    case .fullMatch(let range):
                        let bodyChunkBeforeBoundary = buffer[..<range.lowerBound]
                        buffer.removeSubrange(..<range.upperBound)
                        state = .parsingPart(buffer, .parsingHeaderFields(.init()))
                        return bodyChunkBeforeBoundary.isEmpty ? .none : .emitBodyChunk(bodyChunkBeforeBoundary)
                    }
                }
            }
        }

        enum ReceivedChunkAction: Hashable {

            case none

            case returnNil

            case emitError(ActionError)
        }

        mutating func receivedChunk(_ chunk: ArraySlice<UInt8>?) -> ReceivedChunkAction {
            switch state {
            case .parsingInitialBoundary(var buffer):
                guard let chunk else { return .emitError(.incompleteMultipartMessage) }
                state = .mutating
                buffer.append(contentsOf: chunk)
                state = .parsingInitialBoundary(buffer)
                return .none

            case .parsingPart(var buffer, let part):
                guard let chunk else { return .emitError(.incompleteMultipartMessage) }
                state = .mutating
                buffer.append(contentsOf: chunk)
                state = .parsingPart(buffer, part)
                return .none

            case .finished:
                guard chunk == nil else { return .emitError(.receivedChunkWhenFinished) }
                return .returnNil

            case .mutating: preconditionFailure("Invalid state: \(state)")
            }
        }
    }
}

extension MultipartParser {

    @concurrent mutating func next(_ fetchChunk: @concurrent () async throws -> ArraySlice<UInt8>?) async throws -> MultipartFrame? {
        while true {
            switch stateMachine.readNextPart() {
            case .none: continue
            case .emitError(let actionError): throw ParserError(error: actionError)
            case .returnNil: return nil
            case .emitHeaderFields(let httpFields): return .headerFields(httpFields)
            case .emitBodyChunk(let bodyChunk): return .bodyChunk(bodyChunk)

            case .needsMore:
                let chunk = try await fetchChunk()
                switch stateMachine.receivedChunk(chunk) {
                case .none: continue
                case .returnNil: return nil
                case .emitError(let actionError): throw ParserError(error: actionError)
                }
            }
        }
    }
}
