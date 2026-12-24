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

#if FullFoundation || canImport(Darwin)
    public import Foundation
#elseif canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

public protocol DateTranscoder: Sendable {
    func encode(_: Date) throws -> String

    func decode(_: String) throws -> Date
}

public struct ISO8601DateTranscoder: DateTranscoder, Sendable {

    #if FullFoundation || canImport(Darwin)
        private final class Formatter: Sendable {

            // SAFETY: a date is coded synchronously, so no actor can hold the formatter, and it is not safe for two threads at once.
            let formatter: Lock<ISO8601DateFormatter>

            init(options: ISO8601DateFormatter.Options?) {
                let formatter = ISO8601DateFormatter()
                if let options { formatter.formatOptions = options }
                self.formatter = Lock(formatter)
            }
        }

        private let locked: Formatter

        public init(options: ISO8601DateFormatter.Options? = nil) {
            locked = Formatter(options: options)
        }
    #else
        private let formatStyle: Date.ISO8601FormatStyle

        internal init(formatStyle: Date.ISO8601FormatStyle) { self.formatStyle = formatStyle }
    #endif
}

extension DateTranscoder where Self == ISO8601DateTranscoder {
    public static var iso8601: Self {
        #if FullFoundation || canImport(Darwin)
            ISO8601DateTranscoder()
        #else
            ISO8601DateTranscoder(formatStyle: Date.ISO8601FormatStyle())
        #endif
    }

    public static var iso8601WithFractionalSeconds: Self {
        #if FullFoundation || canImport(Darwin)
            ISO8601DateTranscoder(options: [.withInternetDateTime, .withFractionalSeconds])
        #else
            ISO8601DateTranscoder(formatStyle: Date.ISO8601FormatStyle(includingFractionalSeconds: true))
        #endif
    }
}

extension JSONEncoder.DateEncodingStrategy {
    static func from(dateTranscoder: any DateTranscoder) -> Self {
        .custom { date, encoder in
            let dateAsString = try dateTranscoder.encode(date)
            var container = encoder.singleValueContainer()
            try container.encode(dateAsString)
        }
    }
}

extension JSONDecoder.DateDecodingStrategy {
    static func from(dateTranscoder: any DateTranscoder) -> Self {
        .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)
            return try dateTranscoder.decode(dateString)
        }
    }
}

public protocol CustomCoder: Sendable {

    func customEncode<T: Encodable>(_ value: T) throws -> Data

    func customDecode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T
}

public struct JSONEncodingOptions: OptionSet, Sendable {

    public let rawValue: UInt

    public init(rawValue: UInt) { self.rawValue = rawValue }
}

public struct Configuration: Sendable {

    public var dateTranscoder: any DateTranscoder

    public var jsonEncodingOptions: JSONEncodingOptions

    public var multipartBoundaryGenerator: any MultipartBoundaryGenerator

    public var xmlCoder: (any CustomCoder)?

    public init(
        dateTranscoder: any DateTranscoder = .iso8601,
        jsonEncodingOptions: JSONEncodingOptions = [.sortedKeys, .prettyPrinted],
        multipartBoundaryGenerator: any MultipartBoundaryGenerator = .random,
        xmlCoder: (any CustomCoder)? = nil
    ) {
        self.dateTranscoder = dateTranscoder
        self.jsonEncodingOptions = jsonEncodingOptions
        self.multipartBoundaryGenerator = multipartBoundaryGenerator
        self.xmlCoder = xmlCoder
    }
}

extension ISO8601DateTranscoder {

    public func encode(_ date: Date) throws -> String {
        #if FullFoundation || canImport(Darwin)
            return locked.formatter.withLock { $0.string(from: date) }
        #else
            return self.formatStyle.format(date)
        #endif
    }

    public func decode(_ dateString: String) throws -> Date {
        #if FullFoundation || canImport(Darwin)
            guard let date = locked.formatter.withLock({ $0.date(from: dateString) }) else {
                throw DecodingError.dataCorrupted(
                    .init(codingPath: [], debugDescription: "Expected date string to be ISO8601-formatted.")
                )
            }
            return date
        #else
            try self.formatStyle.parse(dateString)
        #endif
    }
}

extension JSONEncodingOptions {

    public static let prettyPrinted: JSONEncodingOptions = .init(rawValue: 1 << 0)

    public static let sortedKeys: JSONEncodingOptions = .init(rawValue: 1 << 1)

    public static let withoutEscapingSlashes: JSONEncodingOptions = .init(rawValue: 1 << 2)
}
