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

extension ParameterStyle {

    static func resolvedQueryStyleAndExplode(
        name: String,
        style: ParameterStyle?,
        explode: Bool?
    ) throws -> (
        ParameterStyle, Bool
    ) {
        let resolvedStyle = style ?? .defaultForQueryItems
        let resolvedExplode = explode ?? ParameterStyle.defaultExplodeFor(forStyle: resolvedStyle)
        switch resolvedStyle {
        case .form, .deepObject: break

        default:
            throw RuntimeError.unsupportedParameterStyle(
                name: name,
                location: .query,
                style: resolvedStyle,
                explode: resolvedExplode
            )
        }
        return (resolvedStyle, resolvedExplode)
    }
}

extension HTTPField.Name {

    init(validated name: String) throws {
        guard let fieldName = Self(name) else { throw RuntimeError.invalidHeaderFieldName(name) }
        self = fieldName
    }
}

extension HTTPRequest {

    var requiredPath: Substring {
        get throws {
            guard let path else { throw RuntimeError.pathUnset }
            return path[...]
        }
    }
}

enum URICoderLocation {

    case path

    case query

    case headerField

    case formBody
}

extension Converter {

    func uriCoderConfiguration(
        style: ParameterStyle,
        explode: Bool,
        location: URICoderLocation
    )
        -> URICoderConfiguration
    {
        let spaceEscapingCharacter: URICoderConfiguration.SpaceEscapingCharacter
        let spaceUnescapingCharacters: URICoderConfiguration.SpaceUnescapingCharacters
        switch location {
        case .path, .headerField:
            spaceEscapingCharacter = .percentEncoded
            spaceUnescapingCharacters = .onlyPercentEncoded

        case .query:
            spaceEscapingCharacter = .percentEncoded
            spaceUnescapingCharacters = .percentEncodedAndPlus

        case .formBody:
            spaceEscapingCharacter = .plus
            spaceUnescapingCharacters = .percentEncodedAndPlus
        }
        return .init(
            style: .init(style),
            explode: explode,
            spaceEscapingCharacter: spaceEscapingCharacter,
            spaceUnescapingCharacters: spaceUnescapingCharacters,
            dateTranscoder: configuration.dateTranscoder
        )
    }

    func convertToURI<T: Encodable>(
        style: ParameterStyle,
        explode: Bool,
        location: URICoderLocation,
        key: String,
        value: T
    ) throws -> String {
        let encoder = URIEncoder(
            configuration: uriCoderConfiguration(style: style, explode: explode, location: location)
        )
        return try encoder.encode(value, forKey: key)
    }

    func convertFromURI<T: Decodable>(
        style: ParameterStyle,
        explode: Bool,
        location: URICoderLocation,
        key: String,
        encodedValue: Substring
    ) throws -> T {
        let decoder = URIDecoder(
            configuration: uriCoderConfiguration(style: style, explode: explode, location: location)
        )
        return try decoder.decode(T.self, forKey: key, from: encodedValue)
    }

    @concurrent func convertJSONToBodyCodable<T: Decodable>(_ body: HTTPBody) async throws -> T {
        let data = try await Data(collecting: body, upTo: .max)
        return try decoder.decode(T.self, from: data)
    }

    func convertBodyCodableToJSON<T: Encodable>(_ value: T) throws -> HTTPBody {
        let data = try encoder.encode(value)
        return HTTPBody(data)
    }

    @concurrent func convertXMLToBodyCodable<T: Decodable>(_ body: HTTPBody) async throws -> T {
        guard let coder = configuration.xmlCoder else {
            throw RuntimeError.missingCoderForCustomContentType(contentType: OpenAPIMIMEType.xml.description)
        }
        let data = try await Data(collecting: body, upTo: .max)
        return try coder.customDecode(T.self, from: data)
    }

    func convertBodyCodableToXML<T: Encodable>(_ value: T) throws -> HTTPBody {
        guard let coder = configuration.xmlCoder else {
            throw RuntimeError.missingCoderForCustomContentType(contentType: OpenAPIMIMEType.xml.description)
        }
        let data = try coder.customEncode(value)
        return HTTPBody(data)
    }

    @concurrent func convertURLEncodedFormToCodable<T: Decodable>(_ body: HTTPBody) async throws -> T {
        let decoder = URIDecoder(configuration: uriCoderConfiguration(style: .form, explode: true, location: .formBody))
        let data = try await Data(collecting: body, upTo: .max)
        let uriString = Substring(decoding: data, as: UTF8.self)
        return try decoder.decode(T.self, from: uriString)
    }

    func convertBodyCodableToURLFormData<T: Encodable>(_ value: T) throws -> HTTPBody {
        let encoder = URIEncoder(configuration: uriCoderConfiguration(style: .form, explode: true, location: .formBody))
        let encodedString = try encoder.encode(value, forKey: "")
        return HTTPBody(encodedString)
    }

    func convertMultipartToBytes<Part: Sendable>(
        _ multipart: MultipartBody<Part>,
        requirements: MultipartBodyRequirements,
        boundary: String,
        encode: @escaping @Sendable (Part) throws -> MultipartRawPart
    ) -> HTTPBody {
        let untyped = multipart.map { @concurrent part in
            var untypedPart = try encode(part)
            if case .known(let byteCount) = untypedPart.body.length {
                untypedPart.headerFields[.contentLength] = String(byteCount)
            }
            return untypedPart
        }
        let validated = MultipartValidationSequence(upstream: untyped, requirements: requirements)
        let frames = MultipartRawPartsToFramesSequence(upstream: validated)
        let bytes = MultipartFramesToBytesSequence(upstream: frames, boundary: boundary)
        return HTTPBody(bytes, length: .unknown, iterationBehavior: multipart.iterationBehavior)
    }

    func convertBytesToMultipart<Part: Sendable>(
        _ bytes: HTTPBody,
        boundary: String,
        requirements: MultipartBodyRequirements,
        transform: @escaping @Sendable @concurrent (MultipartRawPart) async throws -> Part
    ) -> MultipartBody<Part> {
        let frames = MultipartBytesToFramesSequence(upstream: bytes, boundary: boundary)
        let raw = MultipartFramesToRawPartsSequence(upstream: frames)
        let validated = MultipartValidationSequence(upstream: raw, requirements: requirements)
        let typed = validated.map(transform)
        return .init(typed, iterationBehavior: bytes.iterationBehavior)
    }

    func convertHeaderFieldCodableToJSON<T: Encodable>(_ value: T) throws -> String {
        let data = try headerFieldEncoder.encode(value)
        return String(decoding: data, as: UTF8.self)
    }

    func convertJSONToHeaderFieldCodable<T: Decodable>(_ stringValue: Substring) throws -> T {
        let data = Data(stringValue.utf8)
        return try decoder.decode(T.self, from: data)
    }

    func convertQueryItemCodableToJSON<T: Encodable>(_ value: T, name: String) throws -> String {
        let data = try queryFieldEncoder.encode(value)
        let json = String(decoding: data, as: UTF8.self)
        return try convertToURI(style: .form, explode: true, location: .query, key: name, value: json)
    }

    func convertJSONQueryItemToCodable<T: Decodable>(_ query: Substring, name: String) throws -> T? {
        let uriDecoder = URIDecoder(configuration: uriCoderConfiguration(style: .form, explode: true, location: .query))
        guard let json = try uriDecoder.decodeIfPresent(String.self, forKey: name, from: query) else { return nil }
        return try decoder.decode(T.self, from: Data(json.utf8))
    }

    func setHeaderField<T>(
        in headerFields: inout HTTPFields,
        name: String,
        value: T?,
        convert: (T) throws -> String
    )
        throws
    {
        guard let value else { return }
        try headerFields.append(.init(name: .init(validated: name), value: convert(value)))
    }

    func getHeaderFieldValuesString(in headerFields: HTTPFields, name: String) throws -> String? {
        try headerFields[.init(validated: name)]
    }

    func getOptionalHeaderField<T>(
        in headerFields: HTTPFields,
        name: String,
        as type: T.Type,
        convert: (Substring) throws -> T
    ) throws -> T? {
        guard let stringValue = try getHeaderFieldValuesString(in: headerFields, name: name) else { return nil }
        return try convert(stringValue[...])
    }

    func getRequiredHeaderField<T>(
        in headerFields: HTTPFields,
        name: String,
        as type: T.Type,
        convert: (Substring) throws -> T
    ) throws -> T {
        guard let stringValue = try getHeaderFieldValuesString(in: headerFields, name: name) else {
            throw RuntimeError.missingRequiredHeaderField(name)
        }
        return try convert(stringValue[...])
    }

    func setEscapedQueryItem<T>(
        in request: inout HTTPRequest,
        style: ParameterStyle?,
        explode: Bool?,
        name: String,
        value: T?,
        convert: (T, ParameterStyle, Bool) throws -> String
    ) throws {
        guard let value else { return }
        let (resolvedStyle, resolvedExplode) = try ParameterStyle.resolvedQueryStyleAndExplode(
            name: name,
            style: style,
            explode: explode
        )
        let escapedUriSnippet = try convert(value, resolvedStyle, resolvedExplode)

        let pathAndAll = try request.requiredPath

        let fragmentStart = pathAndAll.firstIndex(of: "#") ?? pathAndAll.endIndex
        let fragment = pathAndAll[fragmentStart..<pathAndAll.endIndex]

        let queryStart = pathAndAll[..<fragmentStart].firstIndex(of: "?")

        let pathEnd = queryStart ?? fragmentStart
        let path = pathAndAll[pathAndAll.startIndex..<pathEnd]

        guard let queryStart else {
            request.path = path + "?\(escapedUriSnippet)\(fragment)"
            return
        }

        let query = pathAndAll[pathAndAll.index(after: queryStart)..<fragmentStart]
        request.path = path + "?\(query)&\(escapedUriSnippet)\(fragment)"
    }

    func getOptionalQueryItem<T>(
        in query: Substring?,
        style: ParameterStyle?,
        explode: Bool?,
        name: String,
        as type: T.Type,
        convert: (Substring, ParameterStyle, Bool) throws -> T?
    ) throws -> T? {
        guard let query, !query.isEmpty else { return nil }
        let (resolvedStyle, resolvedExplode) = try ParameterStyle.resolvedQueryStyleAndExplode(
            name: name,
            style: style,
            explode: explode
        )
        return try convert(query, resolvedStyle, resolvedExplode)
    }

    func getRequiredQueryItem<T>(
        in query: Substring?,
        style: ParameterStyle?,
        explode: Bool?,
        name: String,
        as type: T.Type,
        convert: (Substring, ParameterStyle, Bool) throws -> T
    ) throws -> T {
        guard
            let value = try getOptionalQueryItem(
                in: query,
                style: style,
                explode: explode,
                name: name,
                as: type,
                convert: convert
            )
        else { throw RuntimeError.missingRequiredQueryParameter(name) }
        return value
    }

    func setRequiredRequestBody<T>(
        _ value: T,
        headerFields: inout HTTPFields,
        contentType: String,
        convert: (T) throws -> HTTPBody
    ) rethrows -> HTTPBody {
        let body = try convert(value)
        headerFields[.contentType] = contentType
        if case .known(let length) = body.length { headerFields[.contentLength] = String(length) }
        return body
    }

    func setOptionalRequestBody<T>(
        _ value: T?,
        headerFields: inout HTTPFields,
        contentType: String,
        convert: (T) throws -> HTTPBody
    ) rethrows -> HTTPBody? {
        guard let value else { return nil }
        return try setRequiredRequestBody(
            value,
            headerFields: &headerFields,
            contentType: contentType,
            convert: convert
        )
    }

    @concurrent func getOptionalBufferingRequestBody<T, C>(
        _ type: T.Type,
        from body: HTTPBody?,
        transforming transform: (T) -> C,
        convert: @concurrent (HTTPBody) async throws -> T
    ) async throws -> C? {
        guard let body else { return nil }
        let decoded = try await convert(body)
        return transform(decoded)
    }

    @concurrent func getRequiredBufferingRequestBody<T, C>(
        _ type: T.Type,
        from body: HTTPBody?,
        transforming transform: (T) -> C,
        convert: @concurrent (HTTPBody) async throws -> T
    ) async throws -> C {
        guard
            let body = try await getOptionalBufferingRequestBody(
                type,
                from: body,
                transforming: transform,
                convert: convert
            )
        else { throw RuntimeError.missingRequiredRequestBody }
        return body
    }

    func getOptionalRequestBody<T, C>(
        _ type: T.Type,
        from body: HTTPBody?,
        transforming transform: (T) -> C,
        convert: (HTTPBody) throws -> T
    ) throws -> C? {
        guard let body else { return nil }
        let decoded = try convert(body)
        return transform(decoded)
    }

    func getRequiredRequestBody<T, C>(
        _ type: T.Type,
        from body: HTTPBody?,
        transforming transform: (T) -> C,
        convert: (HTTPBody) throws -> T
    ) throws -> C {
        guard let body = try getOptionalRequestBody(type, from: body, transforming: transform, convert: convert) else {
            throw RuntimeError.missingRequiredRequestBody
        }
        return body
    }

    @concurrent func getBufferingResponseBody<T, C>(
        _ type: T.Type,
        from body: HTTPBody,
        transforming transform: (T) -> C,
        convert: @concurrent (HTTPBody) async throws -> T
    ) async throws -> C {
        let parsedValue = try await convert(body)
        return transform(parsedValue)
    }

    func getResponseBody<T, C>(
        _ type: T.Type,
        from body: HTTPBody,
        transforming transform: (T) -> C,
        convert: (HTTPBody) throws -> T
    ) throws -> C {
        let parsedValue = try convert(body)
        return transform(parsedValue)
    }

    func setResponseBody<T>(
        _ value: T,
        headerFields: inout HTTPFields,
        contentType: String,
        convert: (T) throws -> HTTPBody
    ) rethrows -> HTTPBody {
        let body = try convert(value)
        headerFields[.contentType] = contentType
        if case .known(let length) = body.length { headerFields[.contentLength] = String(length) }
        return body
    }

    func getRequiredRequestPath<T>(
        in pathParameters: [String: Substring],
        name: String,
        as type: T.Type,
        convert: (Substring) throws -> T
    ) throws -> T {
        guard let untypedValue = pathParameters[name] else { throw RuntimeError.missingRequiredPathParameter(name) }
        return try convert(untypedValue)
    }
}
