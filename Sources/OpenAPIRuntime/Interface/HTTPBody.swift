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

import Lock

#if canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

public final class HTTPBody: Sendable {

    public typealias ByteChunk = ArraySlice<UInt8>

    public let iterationBehavior: OpenAPIRuntime.IterationBehavior

    public enum Length: Sendable, Equatable {

        case unknown

        case known(Int64)
    }

    public let length: Length

    private let sequence: AnySequence<ByteChunk>

    // SAFETY: the check is synchronous, so no actor can hold it, and it reads and sets the flag in one step.
    private let iteratorCreated = Lock(false)

    internal var testing_iteratorCreated: Bool { iteratorCreated.withLock { $0 } }

    private func tryToMarkIteratorCreated() throws {
        let wasCreated = iteratorCreated.withLock { created in
            defer { created = true }
            return created
        }
        if iterationBehavior == .single, wasCreated { throw TooManyIterationsError() }
    }

    @usableFromInline init(
        _ sequence: AnySequence<ByteChunk>,
        length: Length,
        iterationBehavior: OpenAPIRuntime.IterationBehavior
    ) {
        self.sequence = sequence
        self.length = length
        self.iterationBehavior = iterationBehavior
    }

    @usableFromInline convenience init(
        _ byteChunks: some Swift.Sequence<ByteChunk> & Sendable,
        length: Length,
        iterationBehavior: OpenAPIRuntime.IterationBehavior
    ) {
        self.init(
            .init(WrappedSyncSequence(sequence: byteChunks)),
            length: length,
            iterationBehavior: iterationBehavior
        )
    }
}

extension HTTPBody: Equatable {
    public static func == (lhs: HTTPBody, rhs: HTTPBody) -> Bool { ObjectIdentifier(lhs) == ObjectIdentifier(rhs) }
}

extension HTTPBody: Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

extension HTTPBody {

    @inlinable public convenience init() {
        self.init(.init(EmptySequence()), length: .known(0), iterationBehavior: .multiple)
    }

    @inlinable public convenience init(_ bytes: ByteChunk, length: Length) {
        self.init([bytes], length: length, iterationBehavior: .multiple)
    }

    @inlinable public convenience init(_ bytes: ByteChunk) {
        self.init([bytes], length: .known(Int64(bytes.count)), iterationBehavior: .multiple)
    }

    @inlinable public convenience init(
        _ bytes: some Swift.Sequence<UInt8> & Sendable,
        length: Length,
        iterationBehavior: OpenAPIRuntime.IterationBehavior
    ) { self.init([ArraySlice(bytes)], length: length, iterationBehavior: iterationBehavior) }

    @inlinable public convenience init(_ bytes: some Swift.Collection<UInt8> & Sendable, length: Length) {
        self.init(ArraySlice(bytes), length: length, iterationBehavior: .multiple)
    }

    @inlinable public convenience init(_ bytes: some Swift.Collection<UInt8> & Sendable) {
        self.init(bytes, length: .known(Int64(bytes.count)))
    }

    @inlinable public convenience init(_ stream: AsyncThrowingStream<ByteChunk, any Swift.Error>, length: HTTPBody.Length) {
        self.init(.init(stream), length: length, iterationBehavior: .single)
    }

    @inlinable public convenience init(_ stream: AsyncStream<ByteChunk>, length: HTTPBody.Length) {
        self.init(.init(stream), length: length, iterationBehavior: .single)
    }

    @inlinable public convenience init<Bytes: AsyncSequence>(
        _ sequence: Bytes,
        length: HTTPBody.Length,
        iterationBehavior: OpenAPIRuntime.IterationBehavior
    ) where Bytes.Element == ByteChunk, Bytes: Sendable {
        self.init(.init(sequence), length: length, iterationBehavior: iterationBehavior)
    }

    @inlinable public convenience init<Bytes: AsyncSequence>(
        _ sequence: Bytes,
        length: HTTPBody.Length,
        iterationBehavior: OpenAPIRuntime.IterationBehavior
    ) where Bytes: Sendable, Bytes.Element: Swift.Sequence & Sendable, Bytes.Element.Element == UInt8 {
        self.init(sequence.map { @concurrent in ArraySlice($0) }, length: length, iterationBehavior: iterationBehavior)
    }
}

extension HTTPBody: AsyncSequence {
    public typealias Element = ByteChunk
    public typealias AsyncIterator = Iterator
    public func makeAsyncIterator() -> AsyncIterator {
        do {
            try tryToMarkIteratorCreated()
            return .init(sequence.makeAsyncIterator())
        } catch { return .init(throwing: error) }
    }
}

extension HTTPBody {

    private struct TooManyBytesError: Swift.Error, CustomStringConvertible, LocalizedError {

        let maxBytes: Int

        var description: String { "OpenAPIRuntime.HTTPBody contains more than the maximum allowed \(maxBytes) bytes." }

        var errorDescription: String? { description }
    }

    private struct TooManyIterationsError: Swift.Error, CustomStringConvertible, LocalizedError {

        var description: String {
            "OpenAPIRuntime.HTTPBody attempted to create a second iterator, but the underlying sequence is only safe to be iterated once."
        }

        var errorDescription: String? { description }
    }

    @concurrent fileprivate func collect(upTo maxBytes: Int) async throws -> ByteChunk {
        if case .known(let knownBytes) = length {
            guard knownBytes <= maxBytes else { throw TooManyBytesError(maxBytes: maxBytes) }
        }

        var buffer = ByteChunk()
        for try await chunk in self {
            guard buffer.count + chunk.count <= maxBytes else { throw TooManyBytesError(maxBytes: maxBytes) }
            buffer.append(contentsOf: chunk)
        }
        return buffer
    }
}

extension HTTPBody.ByteChunk {
    @concurrent public init(collecting body: HTTPBody, upTo maxBytes: Int) async throws {
        self = try await body.collect(upTo: maxBytes)
    }
}

extension Array where Element == UInt8 {
    @concurrent public init(collecting body: HTTPBody, upTo maxBytes: Int) async throws {
        self = try await Array(body.collect(upTo: maxBytes))
    }
}

extension HTTPBody {

    @inlinable public convenience init(_ string: some StringProtocol & Sendable, length: Length) {
        self.init(ByteChunk(string), length: length)
    }

    @inlinable public convenience init(_ string: some StringProtocol & Sendable) { self.init(ByteChunk(string)) }

    @inlinable public convenience init(
        _ stream: AsyncThrowingStream<some StringProtocol & Sendable, any Swift.Error & Sendable>,
        length: HTTPBody.Length
    ) { self.init(.init(stream.map { @concurrent in ByteChunk($0) }), length: length, iterationBehavior: .single) }

    @inlinable public convenience init(_ stream: AsyncStream<some StringProtocol & Sendable>, length: HTTPBody.Length) {
        self.init(.init(stream.map { @concurrent in ByteChunk($0) }), length: length, iterationBehavior: .single)
    }

    @inlinable public convenience init<Strings: AsyncSequence>(
        _ sequence: Strings,
        length: HTTPBody.Length,
        iterationBehavior: OpenAPIRuntime.IterationBehavior
    ) where Strings.Element: StringProtocol & Sendable, Strings: Sendable {
        self.init(.init(sequence.map { @concurrent in ByteChunk($0) }), length: length, iterationBehavior: iterationBehavior)
    }
}

extension HTTPBody.ByteChunk {

    @inlinable init(_ string: some StringProtocol & Sendable) { self = Array(string.utf8)[...] }
}

extension String {
    @concurrent public init(collecting body: HTTPBody, upTo maxBytes: Int) async throws {
        self = try await String(decoding: body.collect(upTo: maxBytes), as: UTF8.self)
    }
}

extension HTTPBody: ExpressibleByStringLiteral {
    public convenience init(stringLiteral value: String) { self.init(value) }
}

extension HTTPBody {

    @inlinable public convenience init(_ bytes: [UInt8]) { self.init(bytes[...]) }
}

extension HTTPBody: ExpressibleByArrayLiteral {
    public typealias ArrayLiteralElement = UInt8
    public convenience init(arrayLiteral elements: UInt8...) { self.init(elements) }
}

extension HTTPBody {

    public convenience init(_ data: Data) { self.init(ArraySlice(data)) }
}

extension Data {
    @concurrent public init(collecting body: HTTPBody, upTo maxBytes: Int) async throws {
        self = try await Data(body.collect(upTo: maxBytes))
    }
}

extension HTTPBody {

    public struct Iterator: AsyncIteratorProtocol {

        public typealias Element = HTTPBody.ByteChunk

        private let produceNext: @concurrent () async throws -> Element?

        @usableFromInline init<Iterator: AsyncIteratorProtocol>(_ iterator: Iterator)
        where Iterator.Element == Element {
            var iterator = iterator
            self.produceNext = { @concurrent in try await iterator.next() }
        }
        fileprivate init(throwing error: any Swift.Error) { self.produceNext = { @concurrent in throw error } }

        @concurrent public mutating func next() async throws -> Element? { try await produceNext() }
    }
}

@available(*, unavailable) extension HTTPBody.Iterator: Sendable {}
