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

import IETF_RFC_3986

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

#if canImport(Darwin)
    import Darwin
#elseif os(Windows)
    import ucrt
    import WinSDK
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(Android)
    import Android
#elseif canImport(Musl)
    import Musl
#elseif canImport(Bionic)
    import Bionic
#elseif canImport(WASILibc)
    import WASILibc
#endif

extension StringProtocol {
    var trimmingLeadingAndTrailingSpaces: String { self.trimming { $0.isWhitespace } }

    func trimming(while predicate: (Character) -> Bool) -> String {
        guard let start = self.firstIndex(where: { !predicate($0) }),
            let end = self.lastIndex(where: { !predicate($0) })
        else { return "" }

        return String(self[start...end])
    }

    @inlinable func replacingOccurrences<Replacement: StringProtocol>(
        of target: String,
        with replacement: Replacement,
        maxReplacements: Int = .max
    ) -> String {
        guard !target.isEmpty, maxReplacements > 0 else { return String(self) }
        var result = ""
        result.reserveCapacity(self.count)
        var searchStart = self.startIndex
        var replacements = 0
        while replacements < maxReplacements,
            let foundRange = self.range(of: target, range: searchStart..<self.endIndex)
        {
            result.append(contentsOf: self[searchStart..<foundRange.lowerBound])
            result.append(contentsOf: replacement)
            searchStart = foundRange.upperBound
            replacements += 1
        }
        result.append(contentsOf: self[searchStart..<self.endIndex])
        return result
    }

    @inlinable func range(of aString: String, range searchRange: Range<Self.Index>? = nil) -> Range<Self.Index>? {
        guard !aString.isEmpty else { return nil }

        var current = searchRange?.lowerBound ?? self.startIndex
        let end = searchRange?.upperBound ?? self.endIndex

        while current < end {
            let searchSlice = self[current..<end]

            if searchSlice.hasPrefix(aString) {
                var foundEnd = current
                while self[current..<foundEnd] != aString { foundEnd = self.index(after: foundEnd) }
                return current..<foundEnd
            }
            current = self.index(after: current)
        }
        return nil
    }

    func addingPercentEncodingAllowingUnreservedAndSpace() -> String {
        String(decoding: IETF.RFC.`3986`.percentEncode(utf8, allowing: unreservedAndSpace), as: UTF8.self)
    }

    func removingPercentEncoding() -> String? {
        IETF.RFC.`3986`.percentDecodedText(self)
    }
}

private let unreservedAndSpace = IETF.RFC.`3986`.ByteSet(
    ascii: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~ "
)

extension Double {
    func toFixed(precision: Int) -> String {
        guard self.isFinite else { return String(describing: self) }

        let isNegative = self < 0
        let absValue = abs(self)

        let multiplier: Double = pow(10, Double(precision))
        let roundedValue = (absValue * multiplier).rounded() / multiplier

        let integerPart = UInt64(roundedValue)
        let fractionalPartDouble = (roundedValue - Double(integerPart)) * multiplier
        let fractionalPart = UInt64(fractionalPartDouble.rounded())

        var fractionalString = String(fractionalPart)
        while fractionalString.count < precision { fractionalString = "0" + fractionalString }

        return "\(isNegative ? "-" : "")\(integerPart).\(fractionalString)"
    }
}
