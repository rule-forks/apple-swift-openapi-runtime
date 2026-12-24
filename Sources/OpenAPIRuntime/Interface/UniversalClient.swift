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

@_spi(Generated) public struct UniversalClient: Sendable {

    public let serverURL: URL

    public let converter: Converter

    public var transport: any ClientTransport

    public var middlewares: [any ClientMiddleware]

    internal init(
        serverURL: URL,
        converter: Converter,
        transport: any ClientTransport,
        middlewares: [any ClientMiddleware]
    ) {
        self.serverURL = serverURL
        self.converter = converter
        self.transport = transport
        self.middlewares = middlewares
    }

    public init(
        serverURL: URL = .defaultOpenAPIServerURL,
        configuration: Configuration = .init(),
        transport: any ClientTransport,
        middlewares: [any ClientMiddleware] = []
    ) {
        self.init(
            serverURL: serverURL,
            converter: Converter(configuration: configuration),
            transport: transport,
            middlewares: middlewares
        )
    }
}

extension UniversalClient {

    @concurrent public func send<OperationInput, OperationOutput>(
        input: OperationInput,
        forOperation operationID: String,
        serializer: @Sendable (OperationInput) throws -> (HTTPRequest, HTTPBody?),
        deserializer: @Sendable @concurrent (HTTPResponse, HTTPBody?) async throws -> OperationOutput
    ) async throws -> OperationOutput where OperationInput: Sendable, OperationOutput: Sendable {
        @concurrent @Sendable func wrappingErrors<R>(
            work: @concurrent () async throws -> R,
            mapError: (any Swift.Error) -> any Swift.Error
        ) async throws
            -> R
        {
            do { return try await work() } catch let error as ClientError { throw error } catch {
                throw mapError(error)
            }
        }
        let baseURL = serverURL
        @Sendable func makeError(
            request: HTTPRequest? = nil,
            requestBody: HTTPBody? = nil,
            baseURL: URL? = nil,
            response: HTTPResponse? = nil,
            responseBody: HTTPBody? = nil,
            error: any Swift.Error
        ) -> any Swift.Error {
            if var error = error as? ClientError {
                error.request = error.request ?? request
                error.requestBody = error.requestBody ?? requestBody
                error.baseURL = error.baseURL ?? baseURL
                error.response = error.response ?? response
                error.responseBody = error.responseBody ?? responseBody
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
            return ClientError(
                operationID: operationID,
                operationInput: input,
                request: request,
                requestBody: requestBody,
                baseURL: baseURL,
                response: response,
                responseBody: responseBody,
                causeDescription: causeDescription,
                underlyingError: underlyingError
            )
        }
        let (request, requestBody): (HTTPRequest, HTTPBody?) = try await wrappingErrors { @concurrent in
            try serializer(input)
        } mapError: { error in
            makeError(error: error)
        }
        var next: @Sendable @concurrent (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?) = {
            @concurrent _request, _body, _url async throws in
            try await wrappingErrors { @concurrent in
                try await transport.send(_request, body: _body, baseURL: _url, operationID: operationID)
            } mapError: { error in
                makeError(
                    request: request,
                    requestBody: requestBody,
                    baseURL: baseURL,
                    error: RuntimeError.transportFailed(error)
                )
            }
        }
        for middleware in middlewares.reversed() {
            let tmp = next
            next = { @concurrent _request, _body, _url async throws in
                try await wrappingErrors { @concurrent in
                    try await middleware.intercept(
                        _request,
                        body: _body,
                        baseURL: _url,
                        operationID: operationID,
                        next: tmp
                    )
                } mapError: { error in
                    makeError(
                        request: request,
                        requestBody: requestBody,
                        baseURL: baseURL,
                        error: RuntimeError.middlewareFailed(middlewareType: type(of: middleware), error)
                    )
                }
            }
        }
        let (response, responseBody): (HTTPResponse, HTTPBody?) = try await next(request, requestBody, baseURL)
        return try await wrappingErrors { @concurrent in
            try await deserializer(response, responseBody)
        } mapError: { error in
            makeError(
                request: request,
                requestBody: requestBody,
                baseURL: baseURL,
                response: response,
                responseBody: responseBody,
                error: error
            )
        }
    }
}
