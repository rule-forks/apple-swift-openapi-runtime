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

public import HTTPTypes

@available(
    *,
    deprecated,
    message: "The server now decodes `+` in query items as a space automatically, you can remove this middleware."
) public struct QuerySpaceNormalizingMiddleware: ServerMiddleware {
    public init() {}

    // swift-format-ignore: AllPublicDeclarationsHaveDocumentation
    @concurrent public func intercept(
        _ request: HTTPTypes.HTTPRequest,
        body: OpenAPIRuntime.HTTPBody?,
        metadata: OpenAPIRuntime.ServerRequestMetadata,
        operationID: String,
        next:
            @Sendable @concurrent (HTTPTypes.HTTPRequest, OpenAPIRuntime.HTTPBody?, OpenAPIRuntime.ServerRequestMetadata)
            async throws -> (HTTPTypes.HTTPResponse, OpenAPIRuntime.HTTPBody?)
    ) async throws -> (HTTPTypes.HTTPResponse, OpenAPIRuntime.HTTPBody?) {
        var request = request
        if let path = request.path {
            let fragmentStart = path.firstIndex(of: "#") ?? path.endIndex
            let pathAndQuery = path[..<fragmentStart]
            if let queryStart = pathAndQuery.firstIndex(of: "?") {
                let queryContentStart = path.index(after: queryStart)
                let query = path[queryContentStart..<fragmentStart]
                if query.contains("+") {
                    var newPath = ""
                    newPath.reserveCapacity(path.count + 2 * query.count)
                    newPath.append(contentsOf: path[..<queryContentStart])
                    for character in query {
                        if character == "+" { newPath.append("%20") } else { newPath.append(character) }
                    }
                    newPath.append(contentsOf: path[fragmentStart...])
                    request.path = newPath
                }
            }
        }
        return try await next(request, body, metadata)
    }
}
