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

#if canImport(FoundationEssentials) && !FullFoundation
    import FoundationEssentials
#else
    import Foundation
#endif

#if canImport(CoreFoundation) && (FullFoundation || canImport(Darwin))
    import CoreFoundation
#endif

public struct OpenAPIValueContainer: Codable, Hashable, Sendable {

    private var _value: (any Sendable)?

    init(validatedValue value: (any Sendable)?) { self._value = value }

    public init(unvalidatedValue: (any Sendable)? = nil) throws {
        try self.init(validatedValue: Self.tryCast(unvalidatedValue))
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self.init(validatedValue: nil)
        } else if let item = try? container.decode(Bool.self) {
            self.init(validatedValue: item)
        } else if let item = try? container.decode(Int.self) {
            self.init(validatedValue: item)
        } else if let item = try? container.decode(Double.self) {
            self.init(validatedValue: item)
        } else if let item = try? container.decode(String.self) {
            self.init(validatedValue: item)
        } else if var container = try? decoder.unkeyedContainer() {
            var items: [(any Sendable)?] = []
            if let count = container.count { items.reserveCapacity(count) }
            while !container.isAtEnd {
                let item = try container.decode(OpenAPIValueContainer.self)
                items.append(item.value)
            }
            self.init(validatedValue: items)
        } else if let container = try? decoder.container(keyedBy: StringKey.self) {
            let keyValuePairs = try container.allKeys.map { key -> (String, (any Sendable)?) in
                let item = try container.decode(OpenAPIValueContainer.self, forKey: key)
                return (key.stringValue, item.value)
            }
            self.init(validatedValue: Dictionary(uniqueKeysWithValues: keyValuePairs))
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "OpenAPIValueContainer cannot be decoded"
            )
        }
    }
    #if canImport(CoreFoundation) && (FullFoundation || canImport(Darwin))
        private func encode(_ value: NSNumber, to container: inout any SingleValueEncodingContainer) throws {
            if value === kCFBooleanTrue {
                try container.encode(true)
            } else if value === kCFBooleanFalse {
                try container.encode(false)
            } else {
                #if canImport(ObjectiveC)
                    let nsNumber = value as CFNumber
                #else
                    let nsNumber = unsafe unsafeBitCast(value, to: CFNumber.self)
                #endif
                let type = CFNumberGetType(nsNumber)
                switch type {
                case .sInt8Type, .charType: try container.encode(value.int8Value)
                case .sInt16Type, .shortType: try container.encode(value.int16Value)
                case .sInt32Type, .intType: try container.encode(value.int32Value)
                case .sInt64Type, .longLongType: try container.encode(value.int64Value)
                case .float32Type, .floatType: try container.encode(value.floatValue)
                case .float64Type, .doubleType, .cgFloatType: try container.encode(value.doubleValue)
                case .nsIntegerType, .longType, .cfIndexType: try container.encode(value.intValue)

                default:
                    throw EncodingError.invalidValue(
                        value,
                        .init(
                            codingPath: container.codingPath,
                            debugDescription: "OpenAPIValueContainer cannot encode NSNumber of the underlying type: \(type)"
                        )
                    )
                }
            }
        }
    #endif
}

extension OpenAPIValueContainer: ExpressibleByBooleanLiteral {
    public init(booleanLiteral value: BooleanLiteralType) { self.init(validatedValue: value) }
}

extension OpenAPIValueContainer: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) { self.init(validatedValue: value) }
}

extension OpenAPIValueContainer: ExpressibleByNilLiteral {
    public init(nilLiteral: ()) { self.init(validatedValue: nil) }
}

extension OpenAPIValueContainer: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int) { self.init(validatedValue: value) }
}

extension OpenAPIValueContainer: ExpressibleByFloatLiteral {
    public init(floatLiteral value: Double) { self.init(validatedValue: value) }
}

public struct OpenAPIObjectContainer: Codable, Hashable, Sendable {

    private var _value: [String: (any Sendable)?]

    init(validatedValue value: [String: (any Sendable)?]) { self._value = value }

    public init() { self.init(validatedValue: [:]) }

    public init(unvalidatedValue: [String: (any Sendable)?]) throws {
        try self.init(validatedValue: Self.tryCast(unvalidatedValue))
    }

    // swift-format-ignore: AllPublicDeclarationsHaveDocumentation
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: StringKey.self)
        let keyValuePairs = try container.allKeys.map { key -> (String, (any Sendable)?) in
            let item = try container.decode(OpenAPIValueContainer.self, forKey: key)
            return (key.stringValue, item.value)
        }
        self.init(validatedValue: Dictionary(uniqueKeysWithValues: keyValuePairs))
    }
}

public struct OpenAPIArrayContainer: Codable, Hashable, Sendable {

    private var _value: [(any Sendable)?]

    init(validatedValue value: [(any Sendable)?]) { self._value = value }

    public init() { self.init(validatedValue: []) }

    public init(unvalidatedValue: [(any Sendable)?]) throws {
        try self.init(validatedValue: Self.tryCast(unvalidatedValue))
    }

    public init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        var items: [(any Sendable)?] = []
        if let count = container.count { items.reserveCapacity(count) }
        while !container.isAtEnd {
            let item = try container.decode(OpenAPIValueContainer.self)
            items.append(item.value)
        }
        self.init(validatedValue: items)
    }
}

extension OpenAPIValueContainer {

    public var value: (any Sendable)? {
        get { _value }
        @available(
            *,
            deprecated,
            message: "Setting `value` directly does not validate the contents. Use `setValidatedValue(_:)` instead."
        ) set { _value = newValue }
    }

    public mutating func setValue(validating newValue: (any Sendable)?) throws {
        self._value = try Self.tryCast(newValue)
    }

    static func tryCast(_ value: (any Sendable)?) throws -> (any Sendable)? {
        guard let value else { return nil }
        #if FullFoundation || canImport(Darwin)
            if value is NSNull { return value }
        #endif
        if let array = value as? [(any Sendable)?] { return try array.map(tryCast(_:)) }
        if let dictionary = value as? [String: (any Sendable)?] { return try dictionary.mapValues(tryCast(_:)) }
        if let value = tryCastPrimitiveType(value) { return value }
        throw EncodingError.invalidValue(
            value,
            .init(codingPath: [], debugDescription: "Type '\(type(of: value))' is not a supported OpenAPI value.")
        )
    }

    static func tryCastPrimitiveType(_ value: any Sendable) -> (any Sendable)? {
        switch value {
        case is String, is Int, is Bool, is Double: return value
        default: return nil
        }
    }

    public func encode(to encoder: any Encoder) throws {
        guard let value else {
            var container = encoder.singleValueContainer()
            try container.encodeNil()
            return
        }
        #if FullFoundation || canImport(Darwin)
            if value is NSNull {
                var container = encoder.singleValueContainer()
                try container.encodeNil()
                return
            }
            #if canImport(CoreFoundation)
                if let nsNumber = value as? NSNumber {
                    var container = encoder.singleValueContainer()
                    try encode(nsNumber, to: &container)
                    return
                }
            #endif
        #endif
        switch value {
        case let value as Bool:
            var container = encoder.singleValueContainer()
            try container.encode(value)

        case let value as Int:
            var container = encoder.singleValueContainer()
            try container.encode(value)

        case let value as Double:
            var container = encoder.singleValueContainer()
            try container.encode(value)

        case let value as String:
            var container = encoder.singleValueContainer()
            try container.encode(value)

        case let value as [(any Sendable)?]:
            var container = encoder.unkeyedContainer()
            for item in value {
                let containerItem = OpenAPIValueContainer(validatedValue: item)
                try container.encode(containerItem)
            }

        case let value as [String: (any Sendable)?]:
            var container = encoder.container(keyedBy: StringKey.self)
            for (itemKey, itemValue) in value {
                try container.encode(OpenAPIValueContainer(validatedValue: itemValue), forKey: StringKey(itemKey))
            }

        default:
            throw EncodingError.invalidValue(
                value,
                .init(codingPath: encoder.codingPath, debugDescription: "OpenAPIValueContainer cannot be encoded")
            )
        }
    }

    public static func == (lhs: OpenAPIValueContainer, rhs: OpenAPIValueContainer) -> Bool {
        switch (lhs.value, rhs.value) {
        case (nil, nil), is (Void, Void): return true
        case (let lhs as Bool, let rhs as Bool): return lhs == rhs
        case (let lhs as Int, let rhs as Int): return lhs == rhs
        case (let lhs as Int64, let rhs as Int64): return lhs == rhs
        case (let lhs as Int32, let rhs as Int32): return lhs == rhs
        case (let lhs as Float, let rhs as Float): return lhs == rhs
        case (let lhs as Double, let rhs as Double): return lhs == rhs
        case (let lhs as String, let rhs as String): return lhs == rhs

        case (let lhs as [(any Sendable)?], let rhs as [(any Sendable)?]):
            guard lhs.count == rhs.count else { return false }
            return zip(lhs, rhs)
                .allSatisfy { lhs, rhs in
                    OpenAPIValueContainer(validatedValue: lhs) == OpenAPIValueContainer(validatedValue: rhs)
                }

        case (let lhs as [String: (any Sendable)?], let rhs as [String: (any Sendable)?]):
            guard lhs.count == rhs.count else { return false }
            guard Set(lhs.keys) == Set(rhs.keys) else { return false }
            for key in lhs.keys {
                guard
                    OpenAPIValueContainer(validatedValue: lhs[key] ?? nil) == OpenAPIValueContainer(validatedValue: rhs[key] ?? nil)
                else { return false }
            }
            return true

        default: return false
        }
    }

    public func hash(into hasher: inout Hasher) {
        switch value {
        case let value as Bool: hasher.combine(value)
        case let value as Int: hasher.combine(value)
        case let value as Double: hasher.combine(value)
        case let value as String: hasher.combine(value)

        case let value as [(any Sendable)?]:
            for item in value { hasher.combine(OpenAPIValueContainer(validatedValue: item)) }

        case let value as [String: (any Sendable)?]:
            for key in value.keys.sorted() {
                hasher.combine(key)
                hasher.combine(OpenAPIValueContainer(validatedValue: value[key]))
            }

        default: break
        }
    }
}

extension OpenAPIObjectContainer {

    public var value: [String: (any Sendable)?] {
        get { _value }
        @available(
            *,
            deprecated,
            message: "Setting `value` directly does not validate the contents. Use `setValidatedValue` instead."
        ) set { _value = newValue }
    }

    public mutating func setValue(validating newValue: [String: (any Sendable)?]) throws {
        self._value = try Self.tryCast(newValue)
    }

    static func tryCast(_ value: [String: (any Sendable)?]) throws -> [String: (any Sendable)?] {
        try value.mapValues(OpenAPIValueContainer.tryCast(_:))
    }

    // swift-format-ignore: AllPublicDeclarationsHaveDocumentation
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: StringKey.self)
        for (itemKey, itemValue) in value {
            try container.encode(OpenAPIValueContainer(validatedValue: itemValue), forKey: StringKey(itemKey))
        }
    }

    // swift-format-ignore: AllPublicDeclarationsHaveDocumentation
    public static func == (lhs: OpenAPIObjectContainer, rhs: OpenAPIObjectContainer) -> Bool {
        let lv = lhs.value
        let rv = rhs.value
        guard lv.count == rv.count else { return false }
        guard Set(lv.keys) == Set(rv.keys) else { return false }
        for key in lv.keys {
            guard OpenAPIValueContainer(validatedValue: lv[key] ?? nil) == OpenAPIValueContainer(validatedValue: rv[key] ?? nil)
            else { return false }
        }
        return true
    }

    // swift-format-ignore: AllPublicDeclarationsHaveDocumentation
    public func hash(into hasher: inout Hasher) {
        for key in value.keys.sorted() {
            hasher.combine(key)
            hasher.combine(OpenAPIValueContainer(validatedValue: value[key]))
        }
    }
}

extension OpenAPIArrayContainer {

    public var value: [(any Sendable)?] {
        get { _value }
        @available(
            *,
            deprecated,
            message: "Setting `value` directly does not validate the contents. Use `setValidatedValue(_:)` instead."
        ) set { _value = newValue }
    }

    public mutating func setValue(validating newValue: [(any Sendable)?]) throws {
        self._value = try Self.tryCast(newValue)
    }

    static func tryCast(_ value: [(any Sendable)?]) throws -> [(any Sendable)?] {
        try value.map(OpenAPIValueContainer.tryCast(_:))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.unkeyedContainer()
        for item in value {
            let containerItem = OpenAPIValueContainer(validatedValue: item)
            try container.encode(containerItem)
        }
    }

    public static func == (lhs: OpenAPIArrayContainer, rhs: OpenAPIArrayContainer) -> Bool {
        let lv = lhs.value
        let rv = rhs.value
        guard lv.count == rv.count else { return false }
        return zip(lv, rv)
            .allSatisfy { lhs, rhs in
                OpenAPIValueContainer(validatedValue: lhs) == OpenAPIValueContainer(validatedValue: rhs)
            }
    }

    public func hash(into hasher: inout Hasher) {
        for item in value { hasher.combine(OpenAPIValueContainer(validatedValue: item)) }
    }
}
