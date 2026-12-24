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

public struct JSONSequenceDeserializationSequence<Upstream: AsyncSequence & Sendable>: Sendable
where Upstream.Element == ArraySlice<UInt8> {

    private let upstream: Upstream

    public init(upstream: Upstream) { self.upstream = upstream }
}

extension JSONSequenceDeserializationSequence: AsyncSequence {

    public typealias Element = ArraySlice<UInt8>

    enum DeserializerError: Swift.Error, CustomStringConvertible, LocalizedError {

        case missingInitialRS

        var description: String {
            switch self {
            case .missingInitialRS: return "Missing an initial <RS> character, the bytes might not be a JSON Sequence."
            }
        }

        var errorDescription: String? { description }
    }

    public struct Iterator<UpstreamIterator: AsyncIteratorProtocol>: AsyncIteratorProtocol
    where UpstreamIterator.Element == Element {

        var upstream: UpstreamIterator

        var records = ByteParts(separator: ASCII.rs, keepsEmpty: false)

        var isStarted = false

        @concurrent public mutating func next() async throws -> ArraySlice<UInt8>? {
            if !isStarted {
                guard let first = try await records.first(from: &upstream) else { return nil }
                guard first == ASCII.rs else { throw DeserializerError.missingInitialRS }
                isStarted = true
            }
            return try await records.next(from: &upstream)
        }
    }

    public func makeAsyncIterator() -> Iterator<Upstream.AsyncIterator> {
        Iterator(upstream: upstream.makeAsyncIterator())
    }
}

@available(*, unavailable) extension JSONSequenceDeserializationSequence.Iterator: Sendable {}

extension AsyncSequence where Element == ArraySlice<UInt8> {

    #if compiler(>=6.2)
        @abi(
            func asDecodedJSONSequence<Event: Decodable>(
                of eventType: Event.Type,
                decoder: JSONDecoder
            )
                -> AsyncThrowingMapSequence<JSONSequenceDeserializationSequence<Self>, Event>
        )
    #endif
    @preconcurrency
    public func asDecodedJSONSequence<Event: Decodable & _OpenAPIRuntimeSendableMetatype>(
        of eventType: Event.Type = Event.self,
        decoder: JSONDecoder = .init()
    ) -> AsyncThrowingMapSequence<JSONSequenceDeserializationSequence<Self>, Event> {
        JSONSequenceDeserializationSequence(upstream: self)
            .map { @concurrent line in try decoder.decode(Event.self, from: Data(line)) }
    }
}
