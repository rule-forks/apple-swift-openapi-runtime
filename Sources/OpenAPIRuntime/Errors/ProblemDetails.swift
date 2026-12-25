// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftOpenAPIGenerator open source project
//
// Copyright (c) 2026 Apple Inc. and the SwiftOpenAPIGenerator project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of SwiftOpenAPIGenerator project authors
//
// SPDX-License-Identifier: Apache-2.0
//
// ===----------------------------------------------------------------------===//

// Changed by rule-forks from the original. The changes are in the history of this repository.

import HTTPTypes

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

internal struct ProblemDetails: Encodable {
    enum ProblemType {

        struct ResponseContentTypeNotAcceptableExtras: Encodable {

            var responseContentType: HTTPField

            var acceptableContentTypes: [String]

            private enum CodingKeys: String, CodingKey {
                case responseContentType
                case acceptableContentTypes
            }

            func encode(to encoder: any Encoder) throws {
                var container = encoder.container(keyedBy: CodingKeys.self)
                try container.encode(responseContentType.value, forKey: .responseContentType)
                try container.encode(acceptableContentTypes, forKey: .acceptableContentTypes)
            }
        }

        case responseContentTypeNotAcceptable(ResponseContentTypeNotAcceptableExtras)

        var urlStub: String {
            switch self {
            case .responseContentTypeNotAcceptable: "response-content-type-not-acceptable"
            }
        }

        var type: URL {
            let documentationBaseURL =
                "https://swiftpackageindex.com/apple/swift-openapi-runtime/documentation/openapiruntime"
            return URL(string: "\(documentationBaseURL)/\(urlStub)")!
        }

        var title: String {
            switch self {
            case .responseContentTypeNotAcceptable: "Response content type not acceptable"
            }
        }

        var extras: (any Encodable)? {
            switch self {
            case .responseContentTypeNotAcceptable(let extras): extras
            }
        }
    }

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes, .prettyPrinted]
        return encoder
    }()

    let problemType: ProblemType

    let detail: String

    let status: Int

    private enum CodingKeys: String, CodingKey {
        case type
        case status
        case title
        case detail
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(problemType.type, forKey: .type)
        try container.encode(status, forKey: .status)
        try container.encode(problemType.title, forKey: .title)
        try container.encode(detail, forKey: .detail)

        if let extras = problemType.extras { try extras.encode(to: encoder) }
    }
}
