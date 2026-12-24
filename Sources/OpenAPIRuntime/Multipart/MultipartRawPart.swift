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

public import HTTPTypes
import Lock

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

public struct MultipartRawPart: Sendable, Hashable {

    public var headerFields: HTTPFields

    public var body: HTTPBody

    public init(headerFields: HTTPFields, body: HTTPBody) {
        self.headerFields = headerFields
        self.body = body
    }
}

public struct MultipartPart<Payload: Sendable & Hashable>: Sendable, Hashable {

    public var payload: Payload

    public var filename: String?

    public init(payload: Payload, filename: String? = nil) {
        self.payload = payload
        self.filename = filename
    }
}

public struct MultipartDynamicallyNamedPart<Payload: Sendable & Hashable>: Sendable, Hashable {

    public var payload: Payload

    public var filename: String?

    public var name: String?

    public init(payload: Payload, filename: String? = nil, name: String? = nil) {
        self.payload = payload
        self.filename = filename
        self.name = name
    }
}

public final class MultipartBody<Part: Sendable>: Sendable {

    public let iterationBehavior: IterationBehavior

    private let sequence: AnySequence<Part>

    // SAFETY: the check is synchronous, so no actor can hold it, and it reads and sets the flag in one step.
    private let iteratorCreated = Lock(false)

    @usableFromInline init(_ sequence: AnySequence<Part>, iterationBehavior: IterationBehavior) {
        self.sequence = sequence
        self.iterationBehavior = iterationBehavior
    }
}

extension MultipartBody: Equatable {

    public static func == (lhs: MultipartBody, rhs: MultipartBody) -> Bool {
        ObjectIdentifier(lhs) == ObjectIdentifier(rhs)
    }
}

extension MultipartBody: Hashable {

    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

extension MultipartBody {

    @inlinable public convenience init<Input: AsyncSequence & Sendable>(
        _ sequence: Input,
        iterationBehavior: IterationBehavior
    ) where Input.Element == Element { self.init(.init(sequence), iterationBehavior: iterationBehavior) }

    @usableFromInline convenience init(
        _ elements: some Swift.Sequence<Element> & Sendable,
        iterationBehavior: IterationBehavior
    ) { self.init(.init(WrappedSyncSequence(sequence: elements)), iterationBehavior: iterationBehavior) }

    @inlinable public convenience init(_ elements: some Swift.Collection<Element> & Sendable) {
        self.init(elements, iterationBehavior: .multiple)
    }

    @inlinable public convenience init(_ stream: AsyncThrowingStream<Element, any Swift.Error>) {
        self.init(.init(stream), iterationBehavior: .single)
    }

    @inlinable public convenience init(_ stream: AsyncStream<Element>) {
        self.init(.init(stream), iterationBehavior: .single)
    }
}

extension MultipartBody: ExpressibleByArrayLiteral {

    public typealias ArrayLiteralElement = Element

    public convenience init(arrayLiteral elements: Element...) { self.init(elements) }
}

extension MultipartBody: AsyncSequence {

    public typealias Element = Part

    public typealias AsyncIterator = Iterator

    public func makeAsyncIterator() -> AsyncIterator {
        do {
            try tryToMarkIteratorCreated()
            return .init(sequence.makeAsyncIterator())
        } catch { return .init(throwing: error) }
    }
}

extension MultipartBody {

    public struct Iterator: AsyncIteratorProtocol {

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

@available(*, unavailable) extension MultipartBody.Iterator: Sendable {}

extension MultipartBody {

    internal var testing_iteratorCreated: Bool { iteratorCreated.withLock { $0 } }

    private struct TooManyIterationsError: Swift.Error, CustomStringConvertible, LocalizedError {

        var description: String {
            "OpenAPIRuntime.MultipartBody attempted to create a second iterator, but the underlying sequence is only safe to be iterated once."
        }

        var errorDescription: String? { description }
    }

    private func tryToMarkIteratorCreated() throws {
        let wasCreated = iteratorCreated.withLock { created in
            defer { created = true }
            return created
        }
        if iterationBehavior == .single, wasCreated { throw TooManyIterationsError() }
    }
}
