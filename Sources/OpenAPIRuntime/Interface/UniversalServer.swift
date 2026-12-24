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

public import HTTPTypes

#if canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

@_spi(Generated) public struct UniversalServer<APIHandler: Sendable>: Sendable {

    public var serverURL: URL

    public var converter: Converter

    public var handler: APIHandler

    public var middlewares: [any ServerMiddleware]

    internal init(serverURL: URL, converter: Converter, handler: APIHandler, middlewares: [any ServerMiddleware]) {
        self.serverURL = serverURL
        self.converter = converter
        self.handler = handler
        self.middlewares = middlewares
    }

    public init(
        serverURL: URL = .defaultOpenAPIServerURL,
        handler: APIHandler,
        configuration: Configuration = .init(),
        middlewares: [any ServerMiddleware] = []
    ) {
        self.init(
            serverURL: serverURL,
            converter: Converter(configuration: configuration),
            handler: handler,
            middlewares: middlewares
        )
    }
}

extension UniversalServer {

    @concurrent public func handle<OperationInput, OperationOutput>(
        request: HTTPRequest,
        requestBody: HTTPBody?,
        metadata: ServerRequestMetadata,
        forOperation operationID: String,
        using handlerMethod: @Sendable @escaping (APIHandler) -> (@concurrent (OperationInput) async throws -> OperationOutput),
        deserializer:
            @Sendable @escaping @concurrent (HTTPRequest, HTTPBody?, ServerRequestMetadata) async throws -> OperationInput,
        serializer: @Sendable @escaping (OperationOutput, HTTPRequest) throws -> (HTTPResponse, HTTPBody?)
    ) async throws -> (HTTPResponse, HTTPBody?) where OperationInput: Sendable, OperationOutput: Sendable {
        @concurrent @Sendable func wrappingErrors<R>(
            work: @concurrent () async throws -> R,
            mapError: (any Swift.Error) -> any Swift.Error
        ) async throws
            -> R
        {
            do { return try await work() } catch let error as ServerError { throw error } catch {
                throw mapError(error)
            }
        }
        @Sendable func makeError(
            input: OperationInput? = nil,
            output: OperationOutput? = nil,
            error: any Swift.Error
        )
            -> any Swift.Error
        {
            if var error = error as? ServerError {
                error.operationInput = error.operationInput ?? input
                error.operationOutput = error.operationOutput ?? output
                return error
            }
            let causeDescription: String
            let underlyingError: any Swift.Error
            if let runtimeError = error as? RuntimeError {
                causeDescription = runtimeError.prettyDescription
                underlyingError = runtimeError.underlyingError ?? error
            } else {
                causeDescription = "Unknown"
                underlyingError = error
            }

            let httpStatus: HTTPResponse.Status
            let httpHeaderFields: HTTPTypes.HTTPFields
            let httpBody: OpenAPIRuntime.HTTPBody?
            if let httpConvertibleError = underlyingError as? (any HTTPResponseConvertible) {
                httpStatus = httpConvertibleError.httpStatus
                httpHeaderFields = httpConvertibleError.httpHeaderFields
                httpBody = httpConvertibleError.httpBody
            } else if let httpConvertibleError = error as? (any HTTPResponseConvertible) {
                httpStatus = httpConvertibleError.httpStatus
                httpHeaderFields = httpConvertibleError.httpHeaderFields
                httpBody = httpConvertibleError.httpBody
            } else {
                httpStatus = .internalServerError
                httpHeaderFields = [:]
                httpBody = nil
            }
            return ServerError(
                operationID: operationID,
                request: request,
                requestBody: requestBody,
                requestMetadata: metadata,
                operationInput: input,
                operationOutput: output,
                causeDescription: causeDescription,
                underlyingError: underlyingError,
                httpStatus: httpStatus,
                httpHeaderFields: httpHeaderFields,
                httpBody: httpBody
            )
        }
        var next: @Sendable @concurrent (HTTPRequest, HTTPBody?, ServerRequestMetadata) async throws -> (HTTPResponse, HTTPBody?) =
            { @concurrent _request, _requestBody, _metadata in
                let input: OperationInput = try await wrappingErrors { @concurrent in
                    do { return try await deserializer(_request, _requestBody, _metadata) } catch let decodingError
                        as DecodingError
                    { throw RuntimeError.failedToParseRequest(decodingError) }
                } mapError: { error in
                    makeError(error: error)
                }
                let output: OperationOutput = try await wrappingErrors { @concurrent in
                    let method = handlerMethod(handler)
                    return try await wrappingErrors { @concurrent in
                        try await method(input)
                    } mapError: { error in
                        makeError(input: input, error: RuntimeError.handlerFailed(error))
                    }
                } mapError: { error in
                    makeError(input: input, error: error)
                }
                return try await wrappingErrors { @concurrent in
                    try serializer(output, _request)
                } mapError: { error in
                    makeError(input: input, output: output, error: error)
                }
            }
        for middleware in middlewares.reversed() {
            let tmp = next
            next = { @concurrent _request, _requestBody, _metadata in
                try await wrappingErrors { @concurrent in
                    try await middleware.intercept(
                        _request,
                        body: _requestBody,
                        metadata: _metadata,
                        operationID: operationID,
                        next: tmp
                    )
                } mapError: { error in
                    makeError(error: RuntimeError.middlewareFailed(middlewareType: type(of: middleware), error))
                }
            }
        }
        return try await next(request, requestBody, metadata)
    }

    public func apiPathComponentsWithServerPrefix(_ path: String) throws -> String {
        guard let components = URLComponents(url: serverURL, resolvingAgainstBaseURL: false) else {
            throw RuntimeError.invalidServerURL(serverURL.absoluteString)
        }
        let prefixPath = components.path
        guard prefixPath == "/" else { return prefixPath + path }
        return path
    }
}
