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

struct MultipartRawPartsToFramesSequence<Upstream: AsyncSequence & Sendable>: Sendable
where Upstream.Element == MultipartRawPart {

    var upstream: Upstream
}

extension MultipartRawPartsToFramesSequence: AsyncSequence {

    typealias Element = MultipartFrame

    func makeAsyncIterator() -> Iterator { Iterator(upstream: upstream.makeAsyncIterator()) }

    struct Iterator: AsyncIteratorProtocol {

        var upstream: Upstream.AsyncIterator

        var serializer: Serializer

        init(upstream: Upstream.AsyncIterator) {
            self.upstream = upstream
            self.serializer = .init(upstream: upstream)
        }

        @concurrent mutating func next() async throws -> Element? { try await serializer.next() }
    }
}

extension MultipartRawPartsToFramesSequence {

    struct StateMachine {

        enum State {

            case initial

            case waitingForPart

            case streamingBody(HTTPBody.AsyncIterator)

            case finished
        }

        private(set) var state: State

        init() { self.state = .initial }

        enum NextAction {

            case returnNil

            case fetchPart

            case fetchBodyChunk(HTTPBody.AsyncIterator)
        }

        mutating func next() -> NextAction {
            switch state {
            case .initial:
                state = .waitingForPart
                return .fetchPart

            case .streamingBody(let iterator): return .fetchBodyChunk(iterator)
            case .finished: return .returnNil
            case .waitingForPart: preconditionFailure("Invalid state: \(state)")
            }
        }

        enum ReceivedPartAction: Hashable {

            case returnNil

            case emitHeaderFields(HTTPFields)
        }

        mutating func receivedPart(_ part: MultipartRawPart?) -> ReceivedPartAction {
            switch state {
            case .waitingForPart:
                guard let part else {
                    state = .finished
                    return .returnNil
                }
                state = .streamingBody(part.body.makeAsyncIterator())
                return .emitHeaderFields(part.headerFields)

            case .finished: return .returnNil
            case .initial, .streamingBody: preconditionFailure("Invalid state: \(state)")
            }
        }

        enum ReceivedBodyChunkAction: Hashable {

            case returnNil

            case fetchPart

            case emitBodyChunk(ArraySlice<UInt8>)
        }

        mutating func receivedBodyChunk(_ bodyChunk: ArraySlice<UInt8>?) -> ReceivedBodyChunkAction {
            switch state {
            case .streamingBody:
                guard let bodyChunk else {
                    state = .waitingForPart
                    return .fetchPart
                }
                return .emitBodyChunk(bodyChunk)

            case .finished: return .returnNil
            case .initial, .waitingForPart: preconditionFailure("Invalid state: \(state)")
            }
        }
    }
}

extension MultipartRawPartsToFramesSequence {

    struct Serializer {

        private var upstream: Upstream.AsyncIterator

        private var stateMachine: StateMachine

        init(upstream: Upstream.AsyncIterator) {
            self.upstream = upstream
            self.stateMachine = .init()
        }

        @concurrent mutating func next() async throws -> MultipartFrame? {
            @concurrent func handleFetchPart() async throws -> MultipartFrame? {
                let part = try await upstream.next()
                switch stateMachine.receivedPart(part) {
                case .returnNil: return nil
                case .emitHeaderFields(let headerFields): return .headerFields(headerFields)
                }
            }
            switch stateMachine.next() {
            case .returnNil: return nil
            case .fetchPart: return try await handleFetchPart()

            case .fetchBodyChunk(var iterator):
                let bodyChunk = try await iterator.next()
                switch stateMachine.receivedBodyChunk(bodyChunk) {
                case .returnNil: return nil
                case .fetchPart: return try await handleFetchPart()
                case .emitBodyChunk(let bodyChunk): return .bodyChunk(bodyChunk)
                }
            }
        }
    }
}
