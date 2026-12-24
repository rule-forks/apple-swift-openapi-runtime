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

@usableFromInline struct AnyIterator<Element: Sendable>: AsyncIteratorProtocol {

    private let produceNext: @concurrent () async throws -> Element?

    @usableFromInline init<Iterator: AsyncIteratorProtocol>(_ iterator: Iterator) where Iterator.Element == Element {
        var iterator = iterator
        self.produceNext = { @concurrent in try await iterator.next() }
    }
}

@available(*, unavailable) extension AnyIterator: Sendable {}

extension AnyIterator {

    @concurrent public mutating func next() async throws -> Element? { try await produceNext() }
}
