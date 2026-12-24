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

import IETF_RFC_9110

enum ASCII {
}

extension RandomAccessCollection where Element: Equatable {

    func firstIndexAfterPrefix(_ expectedElements: some Swift.Sequence<Element>) -> FirstIndexAfterPrefixResult<Self> {
        var index = startIndex
        for expectedElement in expectedElements {
            guard index < endIndex else { return .reachedEndOfSelf }
            guard self[index] == expectedElement else { return .unexpectedPrefix(index) }
            formIndex(after: &index)
        }
        return .index(index)
    }
}

extension RandomAccessCollection where Element: Equatable {

    func longestMatch(_ expectedElements: some Swift.Sequence<Element>) -> LongestMatchResult<Self> {
        var index = startIndex
        while index < endIndex {
            switch self[index...].firstIndexAfterPrefix(expectedElements) {
            case .index(let end): return .fullMatch(index..<end)
            case .reachedEndOfSelf: return .prefixMatch(fromIndex: index)
            case .unexpectedPrefix: formIndex(after: &index)
            }
        }
        return .noMatch
    }
}

extension RandomAccessCollection where Element: Equatable {
    func matchOfOneOf(first: Element, second: Element) -> MatchOfOneOfResult<Self> {
        var index = startIndex
        while index < endIndex {
            let element = self[index]
            if element == first { return .first(index) }
            if element == second { return .second(index) }
            formIndex(after: &index)
        }
        return .noMatch
    }
}

extension ASCII {

    static let dash: UInt8 = 0x2d

    static let cr: UInt8 = 0x0d

    static let lf: UInt8 = 0x0a

    static let rs: UInt8 = 0x1e

    static let colon: UInt8 = 0x3a

    static let space: UInt8 = 0x20

    static let tab: UInt8 = 0x09

    static let dashes: [UInt8] = [dash, dash]

    static let crlf: [UInt8] = [cr, lf]

    static let colonSpace: [UInt8] = [colon, space]

    static let optionalWhitespace: Set<UInt8> = [space, tab]

    static func isValidHeaderFieldNameByte(_ byte: UInt8) -> Bool {
        IETF.RFC.`9110`.Token.isTchar(byte)
    }
}
