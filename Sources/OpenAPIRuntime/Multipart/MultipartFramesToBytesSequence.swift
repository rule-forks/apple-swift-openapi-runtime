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

struct MultipartFramesToBytesSequence<Upstream: AsyncSequence & Sendable>: Sendable
where Upstream.Element == MultipartFrame {

    var upstream: Upstream

    var boundary: String
}

extension MultipartFramesToBytesSequence: AsyncSequence {

    typealias Element = ArraySlice<UInt8>

    func makeAsyncIterator() -> Iterator<Upstream.AsyncIterator> {
        Iterator(upstream: upstream.makeAsyncIterator(), boundary: boundary)
    }

    struct Iterator<UpstreamIterator: AsyncIteratorProtocol>: AsyncIteratorProtocol
    where UpstreamIterator.Element == MultipartFrame {

        private var upstream: UpstreamIterator

        private var serializer: MultipartSerializer

        init(upstream: UpstreamIterator, boundary: String) {
            self.upstream = upstream
            self.serializer = .init(boundary: boundary)
        }

        @concurrent mutating func next() async throws -> ArraySlice<UInt8>? {
            try await serializer.next { @concurrent in try await upstream.next() }
        }
    }
}

struct MultipartSerializer {

    private let boundary: ArraySlice<UInt8>

    private var stateMachine: StateMachine

    private var outBuffer: [UInt8]

    init(boundary: String) {
        self.boundary = ArraySlice(boundary.utf8)
        self.stateMachine = .init()
        self.outBuffer = []
    }
}

extension MultipartSerializer {

    struct SerializerError: Swift.Error, CustomStringConvertible, LocalizedError {

        var error: StateMachine.ActionError

        var description: String {
            switch error {
            case .noHeaderFieldsAtStart: return "No header fields found at the start of the multipart body."
            }
        }

        var errorDescription: String? { description }
    }
}

extension MultipartSerializer {

    private mutating func emitHeaders(_ headerFields: HTTPFields) {
        outBuffer.append(contentsOf: ASCII.crlf)
        let sortedHeaders = headerFields.sorted { a, b in a.name.canonicalName < b.name.canonicalName }
        for headerField in sortedHeaders {
            outBuffer.append(contentsOf: headerField.name.canonicalName.utf8)
            outBuffer.append(contentsOf: ASCII.colonSpace)
            outBuffer.append(contentsOf: headerField.value.utf8)
            outBuffer.append(contentsOf: ASCII.crlf)
        }
        outBuffer.append(contentsOf: ASCII.crlf)
    }

    private mutating func emitBodyChunk(_ bodyChunk: ArraySlice<UInt8>) { outBuffer.append(contentsOf: bodyChunk) }

    private mutating func emitEndOfPart() {
        outBuffer.append(contentsOf: ASCII.crlf)
        outBuffer.append(contentsOf: ASCII.dashes)
        outBuffer.append(contentsOf: boundary)
    }

    private mutating func emitStart() {
        outBuffer.append(contentsOf: ASCII.dashes)
        outBuffer.append(contentsOf: boundary)
    }

    private mutating func emitEnd() {
        outBuffer.append(contentsOf: ASCII.dashes)
        outBuffer.append(contentsOf: ASCII.crlf)
        outBuffer.append(contentsOf: ASCII.crlf)
    }
}

extension MultipartSerializer {

    struct StateMachine {

        enum State: Hashable {

            case initial

            case startedNothingEmittedYet

            case finished

            case emittedHeaders

            case emittedBodyChunk
        }

        private(set) var state: State

        init() { self.state = .initial }

        enum ActionError: Hashable {

            case noHeaderFieldsAtStart
        }

        enum NextAction: Hashable {

            case returnNil

            case emitStart

            case needsMore
        }

        mutating func next() -> NextAction {
            switch state {
            case .initial:
                state = .startedNothingEmittedYet
                return .emitStart

            case .finished: return .returnNil
            case .startedNothingEmittedYet, .emittedHeaders, .emittedBodyChunk: return .needsMore
            }
        }

        enum Event: Hashable {

            case headerFields(HTTPFields)

            case bodyChunk(ArraySlice<UInt8>)

            case endOfPart

            case start

            case end
        }

        enum ReceivedFrameAction: Hashable {

            case returnNil

            case emitEvents([Event])

            case emitError(ActionError)
        }

        mutating func receivedFrame(_ frame: MultipartFrame?) -> ReceivedFrameAction {
            switch state {
            case .initial: preconditionFailure("Invalid state: \(state)")
            case .finished: return .returnNil
            case .startedNothingEmittedYet, .emittedHeaders, .emittedBodyChunk: break
            }
            switch (state, frame) {
            case (.initial, _), (.finished, _): preconditionFailure("Already handled above.")

            case (_, .none):
                state = .finished
                return .emitEvents([.endOfPart, .end])

            case (.startedNothingEmittedYet, .headerFields(let headerFields)):
                state = .emittedHeaders
                return .emitEvents([.headerFields(headerFields)])

            case (.startedNothingEmittedYet, .bodyChunk):
                state = .finished
                return .emitError(.noHeaderFieldsAtStart)

            case (.emittedHeaders, .headerFields(let headerFields)),
                (.emittedBodyChunk, .headerFields(let headerFields)):
                state = .emittedHeaders
                return .emitEvents([.endOfPart, .headerFields(headerFields)])

            case (.emittedHeaders, .bodyChunk(let bodyChunk)), (.emittedBodyChunk, .bodyChunk(let bodyChunk)):
                state = .emittedBodyChunk
                return .emitEvents([.bodyChunk(bodyChunk)])
            }
        }
    }
}

extension MultipartSerializer {

    @concurrent mutating func next(_ fetchFrame: @concurrent () async throws -> MultipartFrame?) async throws -> ArraySlice<UInt8>? {

        func flushedBytes() -> ArraySlice<UInt8> {
            let outChunk = ArraySlice(outBuffer)
            outBuffer.removeAll(keepingCapacity: true)
            return outChunk
        }

        while true {
            switch stateMachine.next() {
            case .returnNil: return nil

            case .emitStart:
                emitStart()
                return flushedBytes()

            case .needsMore:
                let frame = try await fetchFrame()
                switch stateMachine.receivedFrame(frame) {
                case .returnNil: return nil

                case .emitEvents(let events):
                    for event in events {
                        switch event {
                        case .headerFields(let headerFields): emitHeaders(headerFields)
                        case .bodyChunk(let chunk): emitBodyChunk(chunk)
                        case .endOfPart: emitEndOfPart()
                        case .start: emitStart()
                        case .end: emitEnd()
                        }
                    }
                    return flushedBytes()

                case .emitError(let error): throw SerializerError(error: error)
                }
            }
        }
    }
}
