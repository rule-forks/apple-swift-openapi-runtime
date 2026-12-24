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

@usableFromInline struct AnySequence<Element: Sendable>: AsyncSequence, Sendable {

    @usableFromInline let produceIterator: @Sendable () -> AsyncIterator

    @usableFromInline init<Upstream: AsyncSequence>(_ sequence: Upstream)
    where Upstream.Element == Element, Upstream: Sendable {
        self.produceIterator = { .init(sequence.makeAsyncIterator()) }
    }
}

extension AnySequence {

    @usableFromInline typealias AsyncIterator = AnyIterator<Element>

    @usableFromInline func makeAsyncIterator() -> AsyncIterator { produceIterator() }
}
