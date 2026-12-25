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

    public func extractAcceptHeaderIfPresent<T: AcceptableProtocol>(
        in headerFields: HTTPFields
    ) throws
        -> [AcceptHeaderContentType<T>]
    {
        guard let rawValue = headerFields[.accept] else { return AcceptHeaderContentType<T>.defaultValues }
        let rawComponents = rawValue.split(separator: ",").map(String.init).map(\.trimmingLeadingAndTrailingSpaces)
        return try rawComponents.map { rawComponent in
            guard let value = AcceptHeaderContentType<T>(rawValue: rawComponent) else {
                throw RuntimeError.malformedAcceptHeader(rawComponent)
            }
            return value
        }
    }

    public func validateAcceptIfPresent(_ substring: String, in headerFields: HTTPFields) throws {
        guard let acceptHeader = headerFields[.accept] else { return }

        let acceptValues = try acceptHeader.split(separator: ",")
            .map { value -> String in
                guard let mediaRange = value.split(separator: ";").first else {
                    throw RuntimeError.malformedAcceptHeader(String(value))
                }
                return mediaRange.trimmingLeadingAndTrailingSpaces.lowercased()
            }
        if acceptValues.isEmpty { return }
        guard let parsedSubstring = OpenAPIMIMEType(substring) else {
            throw RuntimeError.invalidAcceptSubstring(substring)
        }
        for acceptValue in acceptValues {
            if acceptValue == substring { return }
            guard let parsedAcceptValue = OpenAPIMIMEType(acceptValue) else {
                throw RuntimeError.invalidExpectedContentType(acceptValue)
            }
            if parsedSubstring.satisfies(acceptValue: parsedAcceptValue) { return }
        }
        throw RuntimeError.responseContentTypeNotAcceptable(
            responseContentType: substring,
            acceptableContentTypes: acceptValues
        )
    }

    public func getPathParameterAsURI<T: Decodable>(
        in pathParameters: [String: Substring],
        name: String,
        as type: T.Type
    ) throws -> T {
        try getRequiredRequestPath(
            in: pathParameters,
            name: name,
            as: T.self,
            convert: { encodedString in
                let decoder = URIDecoder(
                    configuration: uriCoderConfiguration(style: .simple, explode: false, location: .path)
                )
                return try decoder.decode(T.self, forKey: name, from: encodedString)
            }
        )
    }

    public func getOptionalQueryItemAsURI<T: Decodable>(
        in query: Substring?,
        style: ParameterStyle?,
        explode: Bool?,
        name: String,
        as type: T.Type
    ) throws -> T? {
        try getOptionalQueryItem(
            in: query,
            style: style,
            explode: explode,
            name: name,
            as: type,
            convert: { query, style, explode in
                let decoder = URIDecoder(
                    configuration: uriCoderConfiguration(style: style, explode: explode, location: .query)
                )
                return try decoder.decodeIfPresent(T.self, forKey: name, from: query)
            }
        )
    }

    public func getRequiredQueryItemAsURI<T: Decodable>(
        in query: Substring?,
        style: ParameterStyle?,
        explode: Bool?,
        name: String,
        as type: T.Type
    ) throws -> T {
        try getRequiredQueryItem(
            in: query,
            style: style,
            explode: explode,
            name: name,
            as: type,
            convert: { query, style, explode in
                let decoder = URIDecoder(
                    configuration: uriCoderConfiguration(style: style, explode: explode, location: .query)
                )
                return try decoder.decode(T.self, forKey: name, from: query)
            }
        )
    }

    public func getOptionalQueryItemAsJSON<T: Decodable>(
        in query: Substring?,
        style: ParameterStyle?,
        explode: Bool?,
        name: String,
        as type: T.Type
    ) throws -> T? {
        try getOptionalQueryItem(
            in: query,
            style: style,
            explode: explode,
            name: name,
            as: type,
            convert: { query, _, _ in try convertJSONQueryItemToCodable(query, name: name) }
        )
    }

    public func getRequiredQueryItemAsJSON<T: Decodable>(
        in query: Substring?,
        style: ParameterStyle?,
        explode: Bool?,
        name: String,
        as type: T.Type
    ) throws -> T {
        guard
            let value = try getOptionalQueryItemAsJSON(in: query, style: style, explode: explode, name: name, as: type)
        else { throw RuntimeError.missingRequiredQueryParameter(name) }
        return value
    }

    @concurrent public func getOptionalRequestBodyAsJSON<T: Decodable, C>(
        _ type: T.Type,
        from data: HTTPBody?,
        transforming transform: (T) -> C
    ) async throws -> C? {
        try await getOptionalBufferingRequestBody(
            type,
            from: data,
            transforming: transform,
            convert: convertJSONToBodyCodable
        )
    }

    @concurrent public func getRequiredRequestBodyAsJSON<T: Decodable, C>(
        _ type: T.Type,
        from data: HTTPBody?,
        transforming transform: (T) -> C
    ) async throws -> C {
        try await getRequiredBufferingRequestBody(
            type,
            from: data,
            transforming: transform,
            convert: convertJSONToBodyCodable
        )
    }

    @concurrent public func getOptionalRequestBodyAsXML<T: Decodable, C>(
        _ type: T.Type,
        from data: HTTPBody?,
        transforming transform: (T) -> C
    ) async throws -> C? {
        try await getOptionalBufferingRequestBody(
            type,
            from: data,
            transforming: transform,
            convert: convertXMLToBodyCodable
        )
    }
    @concurrent public func getRequiredRequestBodyAsXML<T: Decodable, C>(
        _ type: T.Type,
        from data: HTTPBody?,
        transforming transform: (T) -> C
    ) async throws -> C {
        try await getRequiredBufferingRequestBody(
            type,
            from: data,
            transforming: transform,
            convert: convertXMLToBodyCodable
        )
    }

    public func getOptionalRequestBodyAsBinary<C>(
        _ type: HTTPBody.Type,
        from data: HTTPBody?,
        transforming transform: (HTTPBody) -> C
    ) throws -> C? { try getOptionalRequestBody(type, from: data, transforming: transform, convert: { $0 }) }

    public func getRequiredRequestBodyAsBinary<C>(
        _ type: HTTPBody.Type,
        from data: HTTPBody?,
        transforming transform: (HTTPBody) -> C
    ) throws -> C { try getRequiredRequestBody(type, from: data, transforming: transform, convert: { $0 }) }

    @concurrent public func getOptionalRequestBodyAsURLEncodedForm<T: Decodable, C>(
        _ type: T.Type,
        from data: HTTPBody?,
        transforming transform: (T) -> C
    ) async throws -> C? {
        try await getOptionalBufferingRequestBody(
            type,
            from: data,
            transforming: transform,
            convert: convertURLEncodedFormToCodable
        )
    }

    @concurrent public func getRequiredRequestBodyAsURLEncodedForm<T: Decodable, C>(
        _ type: T.Type,
        from data: HTTPBody?,
        transforming transform: (T) -> C
    ) async throws -> C {
        try await getRequiredBufferingRequestBody(
            type,
            from: data,
            transforming: transform,
            convert: convertURLEncodedFormToCodable
        )
    }

    public func getRequiredRequestBodyAsMultipart<C, Part: Sendable>(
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
        guard let data else { throw RuntimeError.missingRequiredRequestBody }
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

    public func setResponseBodyAsJSON<T: Encodable>(
        _ value: T,
        headerFields: inout HTTPFields,
        contentType: String
    )
        throws -> HTTPBody
    {
        try setResponseBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentType),
            convert: convertBodyCodableToJSON
        )
    }
    public func setResponseBodyAsXML<T: Encodable>(
        _ value: T,
        headerFields: inout HTTPFields,
        contentType: String
    )
        throws -> HTTPBody
    {
        try setResponseBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentType),
            convert: convertBodyCodableToXML
        )
    }

    public func setResponseBodyAsBinary(
        _ value: HTTPBody,
        headerFields: inout HTTPFields,
        contentType: String
    ) throws
        -> HTTPBody
    {
        setResponseBody(
            value,
            headerFields: &headerFields,
            contentType: HTTPField(name: .contentType, value: contentType),
            convert: { $0 }
        )
    }

    public func setResponseBodyAsMultipart<Part: Sendable>(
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
        return setResponseBody(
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
}

extension OpenAPIMIMEType {
    fileprivate func satisfies(acceptValue: OpenAPIMIMEType) -> Bool {
        switch (acceptValue.kind, self.kind) {
        case (.concrete, .any), (.concrete, .anySubtype), (.anySubtype, .any):
            return false

        case (.any, _):
            return true

        case (.anySubtype(let acceptType), .anySubtype(let substringType)),
            (.anySubtype(let acceptType), .concrete(let substringType, _)):
            return acceptType.lowercased() == substringType.lowercased()

        case (.concrete(let acceptType, let acceptSubtype), .concrete(let substringType, let substringSubtype)):
            return acceptType.lowercased() == substringType.lowercased()
                && acceptSubtype.lowercased() == substringSubtype.lowercased()
        }
    }
}
