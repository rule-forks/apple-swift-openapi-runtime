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

import HTTPTypes

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

internal enum RuntimeError: Error, CustomStringConvertible, LocalizedError, PrettyStringConvertible {

    case invalidServerURL(String)
    case invalidServerVariableValue(name: String, value: String, allowedValues: [String])
    case invalidExpectedContentType(String)
    case invalidAcceptSubstring(String)
    case invalidHeaderFieldName(String)
    case invalidBase64String(String)

    case failedToDecodeStringConvertibleValue(type: String)
    case missingCoderForCustomContentType(contentType: String)

    enum ParameterLocation: String, CustomStringConvertible {
        case query

        var description: String { rawValue }
    }
    case unsupportedParameterStyle(name: String, location: ParameterLocation, style: ParameterStyle, explode: Bool)

    case missingRequiredHeaderField(String)
    case unexpectedContentTypeHeader(expected: String, received: String)
    case responseContentTypeNotAcceptable(responseContentType: String, acceptableContentTypes: [String])
    case malformedAcceptHeader(String)
    case missingOrMalformedContentDispositionName

    case missingRequiredPathParameter(String)
    case pathUnset

    case missingRequiredQueryParameter(String)

    case missingRequiredRequestBody
    case missingRequiredResponseBody
    case failedToParseRequest(DecodingError)

    case missingRequiredMultipartFormDataContentType
    case missingMultipartBoundaryContentTypeParameter
    case multipartBoundaryTooLong

    case transportFailed(any Error)
    case middlewareFailed(middlewareType: Any.Type, any Error)
    case handlerFailed(any Error)

    case unexpectedResponseStatus(expectedStatus: String, response: any Sendable)
    case unexpectedResponseBody(expectedContent: String, body: any Sendable)

    var underlyingError: (any Error)? {
        switch self {
        case .transportFailed(let error), .handlerFailed(let error), .middlewareFailed(_, let error): return error
        case .failedToParseRequest(let decodingError): return decodingError
        default: return nil
        }
    }

    var description: String { prettyDescription }

    var prettyDescription: String {
        switch self {
        case .invalidServerURL(let string): return "Invalid server URL: \(string)"

        case .invalidServerVariableValue(let name, let value, let allowedValues):
            return
                "Invalid server variable named: '\(name)', which has the value: '\(value)', but the only allowed values are: \(allowedValues.map { "'\($0)'" }.joined(separator: ", "))"

        case .invalidExpectedContentType(let string): return "Invalid expected content type: '\(string)'"
        case .invalidAcceptSubstring(let string): return "Invalid Accept header content type: '\(string)'"
        case .invalidHeaderFieldName(let name): return "Invalid header field name: '\(name)'"

        case .invalidBase64String(let string):
            return "Invalid base64-encoded string (first 128 bytes): '\(string.prefix(128))'"

        case .failedToDecodeStringConvertibleValue(let string): return "Failed to decode a value of type '\(string)'."

        case .missingCoderForCustomContentType(let contentType):
            return "Missing custom coder for content type '\(contentType)'."

        case .unsupportedParameterStyle(let name, let location, let style, let explode):
            return
                "Unsupported parameter style, parameter name: '\(name)', kind: \(location), style: \(style), explode: \(explode)"

        case .missingRequiredHeaderField(let name): return "The required header field named '\(name)' is missing."

        case .unexpectedContentTypeHeader(let expected, let received):
            return "Unexpected content type, expected: \(expected), received: \(received)"

        case .responseContentTypeNotAcceptable(let responseContentType, let acceptableContentTypes):
            let accepted = acceptableContentTypes.joined(separator: ", ")
            return "Response content type not acceptable, content type: \(responseContentType), accepted: \(accepted)"

        case .malformedAcceptHeader(let accept): return "Malformed Accept header: \(accept)"

        case .missingOrMalformedContentDispositionName:
            return "Missing or malformed Content-Disposition header or it's missing a name."

        case .missingRequiredPathParameter(let name): return "Missing required path parameter named: \(name)"
        case .pathUnset: return "Path was not set on the request."
        case .missingRequiredQueryParameter(let name): return "Missing required query parameter named: \(name)"
        case .missingRequiredRequestBody: return "Missing required request body"
        case .missingRequiredResponseBody: return "Missing required response body"
        case .missingRequiredMultipartFormDataContentType: return "Expected a 'multipart/form-data' content type."

        case .missingMultipartBoundaryContentTypeParameter:
            return "Missing 'boundary' parameter in the 'multipart/form-data' content type."

        case .multipartBoundaryTooLong: return "Multipart boundary is too long; RFC 2046 allows at most 70 bytes."
        case .transportFailed: return "Transport threw an error."
        case .middlewareFailed(middlewareType: let type, _): return "Middleware of type '\(type)' threw an error."
        case .handlerFailed: return "User handler threw an error."

        case .unexpectedResponseStatus(let expectedStatus, let response):
            return "Unexpected response, expected status code: \(expectedStatus), response: \(response)"

        case .unexpectedResponseBody(let expectedContentType, let body):
            return "Unexpected response body, expected content type: \(expectedContentType), body: \(body)"

        case .failedToParseRequest(let decodingError):
            return "An error occurred while attempting to parse the request: \(decodingError.prettyDescription)."
        }
    }

    var errorDescription: String? { description }
}

@_spi(Generated) public func throwUnexpectedResponseStatus(
    expectedStatus: String,
    response: any Sendable
) throws
    -> Never
{ throw RuntimeError.unexpectedResponseStatus(expectedStatus: expectedStatus, response: response) }

@_spi(Generated) public func throwUnexpectedResponseBody(expectedContent: String, body: any Sendable) throws -> Never {
    throw RuntimeError.unexpectedResponseBody(expectedContent: expectedContent, body: body)
}

extension RuntimeError: HTTPResponseConvertible {
    public var httpStatus: HTTPTypes.HTTPResponse.Status {
        switch self {
        case .invalidServerURL, .invalidServerVariableValue, .pathUnset: .notFound
        case .invalidExpectedContentType, .unexpectedContentTypeHeader: .unsupportedMediaType
        case .missingCoderForCustomContentType: .unprocessableContent
        case .responseContentTypeNotAcceptable: .notAcceptable

        case .failedToDecodeStringConvertibleValue, .invalidAcceptSubstring, .invalidBase64String,
            .invalidHeaderFieldName, .malformedAcceptHeader, .missingMultipartBoundaryContentTypeParameter,
            .multipartBoundaryTooLong, .missingOrMalformedContentDispositionName, .missingRequiredHeaderField,
            .missingRequiredMultipartFormDataContentType, .missingRequiredQueryParameter, .missingRequiredPathParameter,
            .missingRequiredRequestBody, .unsupportedParameterStyle, .failedToParseRequest:
            .badRequest

        case .handlerFailed, .middlewareFailed, .missingRequiredResponseBody, .transportFailed,
            .unexpectedResponseStatus, .unexpectedResponseBody:
            .internalServerError
        }
    }

    var httpBody: HTTPBody? {
        guard let problemDetails, let data = try? ProblemDetails.encoder.encode(problemDetails) else { return nil }
        return HTTPBody(data)
    }

    var httpHeaderFields: HTTPFields {
        if problemDetails != nil { return [.contentType: "application/problem+json"] } else { return [:] }
    }
}

extension RuntimeError {
    var problemDetails: ProblemDetails? {
        switch self {
        case .invalidServerURL, .invalidServerVariableValue, .pathUnset, .invalidExpectedContentType,
            .unexpectedContentTypeHeader, .missingCoderForCustomContentType, .failedToDecodeStringConvertibleValue,
            .invalidAcceptSubstring, .invalidBase64String, .invalidHeaderFieldName, .malformedAcceptHeader,
            .missingMultipartBoundaryContentTypeParameter, .multipartBoundaryTooLong,
            .missingOrMalformedContentDispositionName, .missingRequiredHeaderField,
            .missingRequiredMultipartFormDataContentType, .missingRequiredQueryParameter, .missingRequiredPathParameter,
            .missingRequiredRequestBody, .unsupportedParameterStyle, .failedToParseRequest, .handlerFailed,
            .middlewareFailed, .missingRequiredResponseBody, .transportFailed, .unexpectedResponseStatus,
            .unexpectedResponseBody:
            return nil

        case .responseContentTypeNotAcceptable(let responseContentType, let acceptableContentTypes):
            return ProblemDetails(
                problemType: .responseContentTypeNotAcceptable(
                    .init(
                        responseContentType: HTTPField(name: .contentType, value: responseContentType),
                        acceptableContentTypes: acceptableContentTypes
                    )
                ),
                detail: prettyDescription,
                status: httpStatus.code
            )
        }
    }
}
