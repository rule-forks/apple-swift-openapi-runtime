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
    import FoundationEssentials
#else
    import Foundation
#endif

extension Converter {

    public func setAcceptHeader<T: AcceptableProtocol>(
        in headerFields: inout HTTPFields,
        contentTypes: [AcceptHeaderContentType<T>]
    ) { headerFields[.accept] = contentTypes.map(\.rawValue).joined(separator: ", ") }

    public func renderedPath(template: String, parameters: [any Encodable]) throws -> String {
        var renderedString = template
        let encoder = URIEncoder(configuration: uriCoderConfiguration(style: .simple, explode: false, location: .path))
        for parameter in parameters {
            let value = try encoder.encode(parameter, forKey: "")
            if renderedString.contains("{}") {
                renderedString = renderedString.replacingOccurrences(of: "{}", with: value, maxReplacements: 1)
            }
        }
        return renderedString
    }

    public func setQueryItemAsURI<T: Encodable>(
        in request: inout HTTPRequest,
        style: ParameterStyle?,
        explode: Bool?,
        name: String,
        value: T?
    ) throws {
        try setEscapedQueryItem(
            in: &request,
            style: style,
            explode: explode,
            name: name,
            value: value,
            convert: { value, style, explode in
                try convertToURI(style: style, explode: explode, location: .query, key: name, value: value)
            }
        )
    }

    public func setQueryItemAsJSON<T: Encodable>(
        in request: inout HTTPRequest,
        style: ParameterStyle?,
        explode: Bool?,
        name: String,
        value: T?
    ) throws {
        try setEscapedQueryItem(
            in: &request,
            style: style,
            explode: explode,
            name: name,
            value: value,
            convert: { value, _, _ in try convertQueryItemCodableToJSON(value, name: name) }
        )
    }

    public func setOptionalRequestBodyAsJSON<T: Encodable>(
        _ value: T?,
        headerFields: inout HTTPFields,
        contentType: String
    ) throws -> HTTPBody? {
        try setOptionalRequestBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentType),
            convert: convertBodyCodableToJSON
        )
    }

    public func setRequiredRequestBodyAsJSON<T: Encodable>(
        _ value: T,
        headerFields: inout HTTPFields,
        contentType: String
    ) throws -> HTTPBody {
        try setRequiredRequestBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentType),
            convert: convertBodyCodableToJSON
        )
    }
    public func setOptionalRequestBodyAsXML<T: Encodable>(
        _ value: T?,
        headerFields: inout HTTPFields,
        contentType: String
    ) throws -> HTTPBody? {
        try setOptionalRequestBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentType),
            convert: convertBodyCodableToXML
        )
    }
    public func setRequiredRequestBodyAsXML<T: Encodable>(
        _ value: T,
        headerFields: inout HTTPFields,
        contentType: String
    ) throws -> HTTPBody {
        try setRequiredRequestBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentType),
            convert: convertBodyCodableToXML
        )
    }

    public func setOptionalRequestBodyAsBinary(
        _ value: HTTPBody?,
        headerFields: inout HTTPFields,
        contentType: String
    )
        throws -> HTTPBody?
    {
        setOptionalRequestBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentType),
            convert: { $0 }
        )
    }

    public func setRequiredRequestBodyAsBinary(
        _ value: HTTPBody,
        headerFields: inout HTTPFields,
        contentType: String
    )
        throws -> HTTPBody
    {
        setRequiredRequestBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentType),
            convert: { $0 }
        )
    }

    public func setOptionalRequestBodyAsURLEncodedForm<T: Encodable>(
        _ value: T,
        headerFields: inout HTTPFields,
        contentType: String
    ) throws -> HTTPBody? {
        try setOptionalRequestBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentType),
            convert: convertBodyCodableToURLFormData
        )
    }

    public func setRequiredRequestBodyAsURLEncodedForm<T: Encodable>(
        _ value: T,
        headerFields: inout HTTPFields,
        contentType: String
    ) throws -> HTTPBody {
        try setRequiredRequestBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentType),
            convert: convertBodyCodableToURLFormData
        )
    }

    public func setRequiredRequestBodyAsMultipart<Part: Sendable>(
        _ value: MultipartBody<Part>,
        headerFields: inout HTTPFields,
        contentType: String,
        allowsUnknownParts: Bool,
        requiredExactlyOncePartNames: Set<String>,
        requiredAtLeastOncePartNames: Set<String>,
        atMostOncePartNames: Set<String>,
        zeroOrMoreTimesPartNames: Set<String>,
        encoding encode: @escaping @Sendable (Part) throws -> MultipartRawPart
    ) throws -> HTTPBody {
        let boundary = configuration.multipartBoundaryGenerator.makeBoundary()
        let contentTypeWithBoundary = contentType + "; boundary=\(boundary)"
        return setRequiredRequestBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentTypeWithBoundary),
            convert: { value in
                convertMultipartToBytes(
                    value,
                    requirements: .init(
                        allowsUnknownParts: allowsUnknownParts,
                        requiredExactlyOncePartNames: requiredExactlyOncePartNames,
                        requiredAtLeastOncePartNames: requiredAtLeastOncePartNames,
                        atMostOncePartNames: atMostOncePartNames,
                        zeroOrMoreTimesPartNames: zeroOrMoreTimesPartNames
                    ),
                    boundary: boundary,
                    encode: encode
                )
            }
        )
    }

    @concurrent public func getResponseBodyAsJSON<T: Decodable, C>(
        _ type: T.Type,
        from data: HTTPBody?,
        transforming transform: (T) -> C
    ) async throws -> C {
        guard let data else { throw RuntimeError.missingRequiredResponseBody }
        return try await getBufferingResponseBody(
            type,
            from: data,
            transforming: transform,
            convert: convertJSONToBodyCodable
        )
    }
    @concurrent public func getResponseBodyAsXML<T: Decodable, C>(
        _ type: T.Type,
        from data: HTTPBody?,
        transforming transform: (T) -> C
    ) async throws -> C {
        guard let data else { throw RuntimeError.missingRequiredResponseBody }
        return try await getBufferingResponseBody(
            type,
            from: data,
            transforming: transform,
            convert: convertXMLToBodyCodable
        )
    }

    public func getResponseBodyAsBinary<C>(
        _ type: HTTPBody.Type,
        from data: HTTPBody?,
        transforming transform: (HTTPBody) -> C
    ) throws -> C {
        guard let data else { throw RuntimeError.missingRequiredResponseBody }
        return try getResponseBody(type, from: data, transforming: transform, convert: { $0 })
    }
    public func getResponseBodyAsMultipart<C, Part: Sendable>(
        _ type: MultipartBody<Part>.Type,
        from data: HTTPBody?,
        transforming transform: @escaping @Sendable (MultipartBody<Part>) throws -> C,
        boundary: String,
        allowsUnknownParts: Bool,
        requiredExactlyOncePartNames: Set<String>,
        requiredAtLeastOncePartNames: Set<String>,
        atMostOncePartNames: Set<String>,
        zeroOrMoreTimesPartNames: Set<String>,
        decoding decoder: @escaping @Sendable @concurrent (MultipartRawPart) async throws -> Part
    ) throws -> C {
        guard let data else { throw RuntimeError.missingRequiredResponseBody }
        let multipart = convertBytesToMultipart(
            data,
            boundary: boundary,
            requirements: .init(
                allowsUnknownParts: allowsUnknownParts,
                requiredExactlyOncePartNames: requiredExactlyOncePartNames,
                requiredAtLeastOncePartNames: requiredAtLeastOncePartNames,
                atMostOncePartNames: atMostOncePartNames,
                zeroOrMoreTimesPartNames: zeroOrMoreTimesPartNames
            ),
            transform: decoder
        )
        return try transform(multipart)
    }
}
