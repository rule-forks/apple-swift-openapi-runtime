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

@usableFromInline struct WrappedSyncSequence<Upstream: Swift.Sequence & Sendable>: AsyncSequence, Sendable
where Upstream.Element: Sendable {

    @usableFromInline typealias AsyncIterator = Iterator<Element>

    @usableFromInline typealias Element = Upstream.Element

    @usableFromInline struct Iterator<IteratorElement: Sendable>: AsyncIteratorProtocol {

        @usableFromInline typealias Element = IteratorElement

        var iterator: any IteratorProtocol<Element>

        @concurrent @usableFromInline mutating func next() async throws -> IteratorElement? { iterator.next() }
    }

    @usableFromInline let sequence: Upstream

    @usableFromInline init(sequence: Upstream) { self.sequence = sequence }

    @usableFromInline func makeAsyncIterator() -> AsyncIterator { Iterator(iterator: sequence.makeIterator()) }
}

@available(*, unavailable) extension WrappedSyncSequence.Iterator: Sendable {}
