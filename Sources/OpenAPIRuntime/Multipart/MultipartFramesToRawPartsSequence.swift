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

struct MultipartFramesToRawPartsSequence<Upstream: AsyncSequence & Sendable>: Sendable
where Upstream.Element == MultipartFrame {

    var upstream: Upstream
}

extension MultipartFramesToRawPartsSequence: AsyncSequence {

    typealias Element = MultipartRawPart

    func makeAsyncIterator() -> Iterator { Iterator(makeUpstreamIterator: { upstream.makeAsyncIterator() }) }

    struct Iterator: AsyncIteratorProtocol {

        var shared: SharedIterator

        var bodyClosure: @Sendable @concurrent () async throws -> ArraySlice<UInt8>?

        init(makeUpstreamIterator: @Sendable () -> Upstream.AsyncIterator) {
            let shared = SharedIterator(makeUpstreamIterator: makeUpstreamIterator)
            self.shared = shared
            self.bodyClosure = { @concurrent in try await shared.nextFromBodySubsequence() }
        }

        @concurrent mutating func next() async throws -> Element? {
            try await shared.nextFromPartSequence(bodyClosure: bodyClosure)
        }
    }
}

extension HTTPBody {

    fileprivate convenience init(
        headerFields: HTTPFields,
        bodyClosure: @escaping @Sendable @concurrent () async throws -> ArraySlice<UInt8>?
    ) {
        let stream = AsyncThrowingStream(unfolding: bodyClosure)
        let length: HTTPBody.Length
        if let contentLengthString = headerFields[.contentLength], let contentLength = Int(contentLengthString) {
            length = .known(Int64(contentLength))
        } else {
            length = .unknown
        }
        self.init(stream, length: length)
    }
}

extension MultipartFramesToRawPartsSequence {

    struct StateMachine {

        enum State: Hashable {

            case initial

            case waitingToSendHeaders(HTTPFields?)

            case streamingBody

            case finished
        }

        private(set) var state: State

        init() { self.state = .initial }

        enum ActionError: Hashable {

            case partSequenceNextCalledBeforeBodyWasConsumed

            case receivedBodyChunkInInitial

            case receivedBodyChunkWhenWaitingForHeaders

            case receivedFrameWhenAlreadyHasUnsentHeaders
        }

        enum NextFromPartSequenceAction: Hashable {

            case returnNil

            case fetchFrame

            case emitError(ActionError)

            case emitPart(HTTPFields)
        }

        mutating func nextFromPartSequence() -> NextFromPartSequenceAction {
            switch state {
            case .initial:
                state = .waitingToSendHeaders(nil)
                return .fetchFrame

            case .waitingToSendHeaders(.some(let headers)):
                state = .streamingBody
                return .emitPart(headers)

            case .waitingToSendHeaders(.none), .streamingBody:
                state = .finished
                return .emitError(.partSequenceNextCalledBeforeBodyWasConsumed)

            case .finished: return .returnNil
            }
        }

        enum PartReceivedFrameAction: Hashable {

            case returnNil

            case emitError(ActionError)

            case emitPart(HTTPFields)
        }

        mutating func partReceivedFrame(_ frame: MultipartFrame?) -> PartReceivedFrameAction {
            switch state {
            case .initial: preconditionFailure("Haven't asked for a part chunk, how did we receive one?")

            case .waitingToSendHeaders(.some):
                state = .finished
                return .emitError(.receivedFrameWhenAlreadyHasUnsentHeaders)

            case .waitingToSendHeaders(.none):
                guard let frame else {
                    state = .finished
                    return .returnNil
                }
                switch frame {
                case .headerFields(let headers):
                    state = .streamingBody
                    return .emitPart(headers)

                case .bodyChunk:
                    state = .finished
                    return .emitError(.receivedBodyChunkWhenWaitingForHeaders)
                }

            case .streamingBody:
                state = .finished
                return .emitError(.partSequenceNextCalledBeforeBodyWasConsumed)

            case .finished: return .returnNil
            }
        }

        enum NextFromBodySubsequenceAction: Hashable {

            case returnNil

            case fetchFrame

            case emitError(ActionError)
        }

        mutating func nextFromBodySubsequence() -> NextFromBodySubsequenceAction {
            switch state {
            case .initial:
                state = .finished
                return .emitError(.receivedBodyChunkInInitial)

            case .waitingToSendHeaders:
                state = .finished
                return .emitError(.receivedBodyChunkWhenWaitingForHeaders)

            case .streamingBody: return .fetchFrame
            case .finished: return .returnNil
            }
        }

        enum BodyReceivedFrameAction: Hashable {

            case returnNil

            case returnChunk(ArraySlice<UInt8>)

            case emitError(ActionError)
        }

        mutating func bodyReceivedFrame(_ frame: MultipartFrame?) -> BodyReceivedFrameAction {
            switch state {
            case .initial: preconditionFailure("Haven't asked for a frame, how did we receive one?")

            case .waitingToSendHeaders:
                state = .finished
                return .emitError(.receivedBodyChunkWhenWaitingForHeaders)

            case .streamingBody:
                guard let frame else {
                    state = .finished
                    return .returnNil
                }
                switch frame {
                case .headerFields(let headers):
                    state = .waitingToSendHeaders(headers)
                    return .returnNil

                case .bodyChunk(let bodyChunk): return .returnChunk(bodyChunk)
                }

            case .finished: return .returnNil
            }
        }
    }
}

extension MultipartFramesToRawPartsSequence {

    actor SharedIterator {

        private var upstream: Upstream.AsyncIterator

        private var stateMachine: StateMachine

        init(makeUpstreamIterator: @Sendable () -> Upstream.AsyncIterator) {
            let upstream = makeUpstreamIterator()
            self.upstream = upstream
            self.stateMachine = .init()
        }

        struct IteratorError: Swift.Error, CustomStringConvertible, LocalizedError {

            let error: StateMachine.ActionError

            var description: String {
                switch error {
                case .partSequenceNextCalledBeforeBodyWasConsumed:
                    return
                        "The outer part sequence was asked for the next element before the current part's inner body sequence was fully consumed."

                case .receivedBodyChunkInInitial:
                    return
                        "Received a body chunk from the upstream sequence as the first element, instead of header fields."

                case .receivedBodyChunkWhenWaitingForHeaders:
                    return "Received a body chunk from the upstream sequence when expecting header fields."

                case .receivedFrameWhenAlreadyHasUnsentHeaders:
                    return "Received another frame before the current frame with header fields was written out."
                }
            }

            var errorDescription: String? { description }
        }

        func nextFromPartSequence(
            bodyClosure: @escaping @Sendable @concurrent () async throws -> ArraySlice<UInt8>?
        ) async throws
            -> Element?
        {
            switch stateMachine.nextFromPartSequence() {
            case .returnNil: return nil

            case .fetchFrame:
                var upstream = upstream
                let frame = try await upstream.next(isolation: self)
                self.upstream = upstream
                switch stateMachine.partReceivedFrame(frame) {
                case .returnNil: return nil
                case .emitError(let error): throw IteratorError(error: error)

                case .emitPart(let headers):
                    let body = HTTPBody(headerFields: headers, bodyClosure: bodyClosure)
                    return .init(headerFields: headers, body: body)
                }

            case .emitError(let error): throw IteratorError(error: error)

            case .emitPart(let headers):
                let body = HTTPBody(headerFields: headers, bodyClosure: bodyClosure)
                return .init(headerFields: headers, body: body)
            }
        }

        func nextFromBodySubsequence() async throws -> ArraySlice<UInt8>? {
            switch stateMachine.nextFromBodySubsequence() {
            case .returnNil: return nil

            case .fetchFrame:
                var upstream = upstream
                let frame = try await upstream.next(isolation: self)
                self.upstream = upstream
                switch stateMachine.bodyReceivedFrame(frame) {
                case .returnNil: return nil
                case .returnChunk(let bodyChunk): return bodyChunk
                case .emitError(let error): throw IteratorError(error: error)
                }

            case .emitError(let error): throw IteratorError(error: error)
            }
        }
    }
}
