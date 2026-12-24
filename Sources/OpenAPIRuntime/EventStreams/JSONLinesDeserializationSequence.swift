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

public struct JSONLinesDeserializationSequence<Upstream: AsyncSequence & Sendable>: Sendable
where Upstream.Element == ArraySlice<UInt8> {

    private let upstream: Upstream

    public init(upstream: Upstream) { self.upstream = upstream }
}

extension JSONLinesDeserializationSequence: AsyncSequence {

    public typealias Element = ArraySlice<UInt8>

    public struct Iterator<UpstreamIterator: AsyncIteratorProtocol>: AsyncIteratorProtocol
    where UpstreamIterator.Element == Element {

        var upstream: UpstreamIterator

        var lines = ByteParts(separator: ASCII.lf, keepsEmpty: true)

        @concurrent public mutating func next() async throws -> ArraySlice<UInt8>? {
            try await lines.next(from: &upstream)
        }
    }

    public func makeAsyncIterator() -> Iterator<Upstream.AsyncIterator> {
        Iterator(upstream: upstream.makeAsyncIterator())
    }
}

@available(*, unavailable) extension JSONLinesDeserializationSequence.Iterator: Sendable {}

extension AsyncSequence where Element == ArraySlice<UInt8> {

    #if compiler(>=6.2)
        @abi(
            func asDecodedJSONLines<Event: Decodable>(
                of eventType: Event.Type,
                decoder: JSONDecoder
            )
                -> AsyncThrowingMapSequence<JSONLinesDeserializationSequence<Self>, Event>
        )
    #endif
    @preconcurrency
    public func asDecodedJSONLines<Event: Decodable & _OpenAPIRuntimeSendableMetatype>(
        of eventType: Event.Type = Event.self,
        decoder: JSONDecoder = .init()
    ) -> AsyncThrowingMapSequence<JSONLinesDeserializationSequence<Self>, Event> {
        JSONLinesDeserializationSequence(upstream: self)
            .map { @concurrent line in try decoder.decode(Event.self, from: Data(line)) }
    }
}
