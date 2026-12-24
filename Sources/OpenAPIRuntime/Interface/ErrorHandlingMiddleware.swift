// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftOpenAPIGenerator open source project
//
// Copyright (c) 2024 Apple Inc. and the SwiftOpenAPIGenerator project authors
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

public struct ErrorHandlingMiddleware: ServerMiddleware {
    public init() {}
}

public protocol HTTPResponseConvertible {

    var httpStatus: HTTPResponse.Status { get }

    var httpHeaderFields: HTTPTypes.HTTPFields { get }

    var httpBody: OpenAPIRuntime.HTTPBody? { get }
}

extension HTTPResponseConvertible {

    // swift-format-ignore: AllPublicDeclarationsHaveDocumentation
    public var httpHeaderFields: HTTPTypes.HTTPFields { [:] }

    // swift-format-ignore: AllPublicDeclarationsHaveDocumentation
    public var httpBody: OpenAPIRuntime.HTTPBody? { nil }
}

extension ErrorHandlingMiddleware {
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
        do { return try await next(request, body, metadata) } catch {
            guard let serverError = error as? ServerError else {
                return (HTTPResponse(status: .internalServerError), nil)
            }
            return (
                HTTPResponse(status: serverError.httpStatus, headerFields: serverError.httpHeaderFields),
                serverError.httpBody
            )
        }
    }
}
