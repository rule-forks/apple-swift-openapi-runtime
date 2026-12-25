import Foundation
import HTTPTypes
@_spi(Generated) import OpenAPIRuntime

enum Reading {
    static let converter = Writing.converter

    static func path(_ wire: String) -> String {
        let parameters = ["a": wire[...]]
        return [
            outcome { try converter.getPathParameterAsURI(in: parameters, name: "a", as: String.self).debugDescription },
            outcome { try "\(converter.getPathParameterAsURI(in: parameters, name: "a", as: [String].self))" },
            outcome { try described(converter.getPathParameterAsURI(in: parameters, name: "a", as: [String: String].self)) },
            outcome { try "\(converter.getPathParameterAsURI(in: parameters, name: "a", as: Int.self))" },
            outcome { try "\(converter.getPathParameterAsURI(in: parameters, name: "a", as: Double.self))" },
            outcome { try "\(converter.getPathParameterAsURI(in: parameters, name: "a", as: Bool.self))" },
        ].joined(separator: "\n")
    }

    static func query(_ wire: String) -> String {
        var read: [String] = []
        for (style, explode) in [(ParameterStyle.form, true), (.form, false), (.deepObject, true)] {
            read.append(outcome { try converter.getRequiredQueryItemAsURI(in: wire[...], style: style, explode: explode, name: "a", as: String.self).debugDescription })
            read.append(outcome { try "\(converter.getRequiredQueryItemAsURI(in: wire[...], style: style, explode: explode, name: "a", as: [String].self))" })
            read.append(outcome { try described(converter.getRequiredQueryItemAsURI(in: wire[...], style: style, explode: explode, name: "a", as: [String: String].self)) })
        }
        return read.joined(separator: "\n")
    }

    static func header(_ wire: String) -> String {
        guard let name = HTTPField.Name("x-a") else { return "no name" }
        var fields: HTTPFields = [:]
        fields[name] = wire
        return [
            outcome { try converter.getRequiredHeaderFieldAsURI(in: fields, name: "x-a", as: String.self).debugDescription },
            outcome { try "\(converter.getRequiredHeaderFieldAsURI(in: fields, name: "x-a", as: [String].self))" },
            outcome { try described(converter.getRequiredHeaderFieldAsURI(in: fields, name: "x-a", as: [String: String].self)) },
        ].joined(separator: "\n")
    }

    static func form(_ wire: String) throws -> String {
        let text = try waited {
            try await converter.getRequiredRequestBodyAsURLEncodedForm([String: String].self, from: HTTPBody(wire), transforming: { described($0) })
        }
        let value = try waited {
            try await converter.getRequiredRequestBodyAsURLEncodedForm(Form.self, from: HTTPBody(wire), transforming: { "\($0)" })
        }
        return text + "\n" + value
    }

    static func back(_ value: Value) throws -> String {
        let path = try converter.renderedPath(template: "{}", parameters: [value.text])
        let text = try converter.getPathParameterAsURI(in: ["a": path[...]], name: "a", as: String.self)
        var request = HTTPRequest(method: .get, scheme: nil, authority: nil, path: "/a")
        try converter.setQueryItemAsURI(in: &request, style: .form, explode: true, name: "a", value: value.list)
        let query = request.path?.drop { $0 != "?" }.dropFirst()
        let list = try converter.getOptionalQueryItemAsURI(in: query, style: .form, explode: true, name: "a", as: [String].self)
        var fields: HTTPFields = [:]
        let body = try converter.setRequiredRequestBodyAsURLEncodedForm(value, headerFields: &fields, contentType: "application/x-www-form-urlencoded")
        let form = try waited {
            try await converter.getRequiredRequestBodyAsURLEncodedForm(Value.self, from: body, transforming: { described($0) })
        }
        return "\(text.debugDescription) \(list.map { "\($0)" } ?? "nil")\n\(form)"
    }

    static func lines(_ chunks: Chunks) throws -> String {
        try parts(of: JSONLinesDeserializationSequence(upstream: chunks.stream))
    }

    static func sequence(_ chunks: Chunks) throws -> String {
        try parts(of: JSONSequenceDeserializationSequence(upstream: chunks.stream))
    }

    static func parts<Parts: AsyncSequence & Sendable>(of parts: Parts) throws -> String where Parts.Element == ArraySlice<UInt8> {
        try waited {
            var given: [String] = []
            do {
                for try await part in parts { given.append("\(Array(part))") }
            } catch {
                throw Refusal(given: given, error: error)
            }
            return given.joined(separator: "\n")
        }
    }

    static func multipart(_ chunks: Chunks) throws -> String {
        let body = HTTPBody(chunks.stream, length: .unknown)
        let multipart = try converter.getRequiredRequestBodyAsMultipart(
            MultipartBody<String>.self,
            from: body,
            transforming: { $0 },
            boundary: "B",
            allowsUnknownParts: true,
            requiredExactlyOncePartNames: [],
            requiredAtLeastOncePartNames: [],
            atMostOncePartNames: [],
            zeroOrMoreTimesPartNames: [],
            decoding: { part in
                let fields = part.headerFields.map { "\($0.name.rawName.debugDescription): \($0.value.debugDescription)" }
                let bytes = try await [UInt8](collecting: part.body, upTo: 1_000_000)
                return "\(fields) \(bytes)"
            }
        )
        return try waited {
            var given: [String] = []
            do {
                for try await part in multipart { given.append(part) }
            } catch {
                throw Refusal(given: given, error: error)
            }
            return given.joined(separator: "\n")
        }
    }
}
