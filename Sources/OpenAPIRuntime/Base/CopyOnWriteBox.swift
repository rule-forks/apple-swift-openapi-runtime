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

public import Ownership

@_spi(Generated) public struct CopyOnWriteBox<Wrapped> {

    @usableFromInline internal var storage: Ownership.Box<Wrapped>

    public init(value: Wrapped) { self.storage = Ownership.Box(value) }
}

extension CopyOnWriteBox: Encodable where Wrapped: Encodable {

    @inlinable public func encode(to encoder: any Encoder) throws { try value.encode(to: encoder) }
}

extension CopyOnWriteBox: Decodable where Wrapped: Decodable {

    @inlinable public init(from decoder: any Decoder) throws {
        let value = try Wrapped(from: decoder)
        self.init(value: value)
    }
}

extension CopyOnWriteBox: Equatable where Wrapped: Equatable {

    @inlinable public static func == (lhs: CopyOnWriteBox<Wrapped>, rhs: CopyOnWriteBox<Wrapped>) -> Bool {
        lhs.value == rhs.value
    }
}

extension CopyOnWriteBox: Hashable where Wrapped: Hashable {

    @inlinable public func hash(into hasher: inout Hasher) { hasher.combine(value) }
}

extension CopyOnWriteBox: CustomStringConvertible where Wrapped: CustomStringConvertible {

    @inlinable public var description: String { value.description }
}

extension CopyOnWriteBox: CustomDebugStringConvertible where Wrapped: CustomDebugStringConvertible {

    @inlinable public var debugDescription: String { value.debugDescription }
}

extension CopyOnWriteBox: Sendable where Wrapped: Sendable {}

extension CopyOnWriteBox {

    @inlinable public var value: Wrapped {
        get { storage.value }
        _modify { yield &storage.value }
    }
}
