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

@usableFromInline struct EmptySequence<Element: Sendable>: AsyncSequence, Sendable {

    @usableFromInline typealias AsyncIterator = EmptyIterator<Element>

    @usableFromInline struct EmptyIterator<IteratorElement: Sendable>: AsyncIteratorProtocol {

        @concurrent @usableFromInline mutating func next() async throws -> IteratorElement? { nil }
    }

    @usableFromInline init() {}

    @usableFromInline func makeAsyncIterator() -> AsyncIterator { EmptyIterator() }
}

@available(*, unavailable) extension EmptySequence.EmptyIterator: Sendable {}
