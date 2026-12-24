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

#if canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

public struct JSONLinesSerializationSequence<Upstream: AsyncSequence & Sendable>: Sendable
where Upstream.Element == ArraySlice<UInt8> {

    private let upstream: Upstream

    public init(upstream: Upstream) { self.upstream = upstream }
}

extension JSONLinesSerializationSequence: AsyncSequence {

    public typealias Element = ArraySlice<UInt8>

    public struct Iterator<UpstreamIterator: AsyncIteratorProtocol>: AsyncIteratorProtocol
    where UpstreamIterator.Element == Element {

        var upstream: UpstreamIterator

        var stateMachine: StateMachine = .init()

        @concurrent public mutating func next() async throws -> ArraySlice<UInt8>? {
            while true {
                switch stateMachine.next() {
                case .returnNil: return nil

                case .needsMore:
                    let value = try await upstream.next()
                    switch stateMachine.receivedValue(value) {
                    case .returnNil: return nil
                    case .emitBytes(let bytes): return bytes
                    }
                }
            }
        }
    }

    public func makeAsyncIterator() -> Iterator<Upstream.AsyncIterator> {
        Iterator(upstream: upstream.makeAsyncIterator())
    }
}

@available(*, unavailable) extension JSONLinesSerializationSequence.Iterator: Sendable {}

extension AsyncSequence where Element: Encodable & Sendable, Self: Sendable {

    public func asEncodedJSONLines(
        encoder: JSONEncoder = {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            return encoder
        }()
    ) -> JSONLinesSerializationSequence<AsyncThrowingMapSequence<Self, ArraySlice<UInt8>>> {
        .init(upstream: map { @concurrent event in try ArraySlice(encoder.encode(event)) })
    }
}

extension JSONLinesSerializationSequence.Iterator {

    struct StateMachine {

        enum State {

            case running

            case finished
        }

        private(set) var state: State

        init() { self.state = .running }

        enum NextAction {

            case returnNil

            case needsMore
        }

        mutating func next() -> NextAction {
            switch state {
            case .running: return .needsMore
            case .finished: return .returnNil
            }
        }

        enum ReceivedValueAction {

            case returnNil

            case emitBytes(ArraySlice<UInt8>)
        }

        mutating func receivedValue(_ value: ArraySlice<UInt8>?) -> ReceivedValueAction {
            switch state {
            case .running:
                guard let value else {
                    state = .finished
                    return .returnNil
                }
                var buffer = value
                buffer.append(ASCII.lf)
                return .emitBytes(ArraySlice(buffer))

            case .finished: preconditionFailure("Invalid state")
            }
        }
    }
}
