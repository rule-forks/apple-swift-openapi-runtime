import Foundation
import HTTPTypes
@_spi(Generated) import OpenAPIRuntime

enum Writing {
    static let converter = Converter(configuration: Configuration())

    static func values(_ value: Value) -> [(String, any Encodable)] {
        [
            ("text", value.text), ("list", value.list), ("dictionary", value.dictionary), ("int", value.int),
            ("double", value.double), ("flag", value.flag), ("structure", value),
        ]
    }

    static func paths(_ value: Value) -> String {
        values(value).map { name, value in
            "\(name): " + outcome { try converter.renderedPath(template: "/a/{}/b", parameters: [value]).debugDescription }
        }.joined(separator: "\n")
    }

    static func queries(_ value: Value) -> String {
        var written: [String] = []
        for (name, value) in values(value) {
            for (style, explode) in [(ParameterStyle.form, true), (.form, false), (.deepObject, true)] {
                written.append(
                    "\(name) \(style) \(explode): "
                        + outcome {
                            var request = HTTPRequest(method: .get, scheme: nil, authority: nil, path: "/a")
                            try converter.setQueryItemAsURI(in: &request, style: style, explode: explode, name: name, value: value)
                            return "\(request.path ?? "nil")".debugDescription
                        }
                )
            }
        }
        return written.joined(separator: "\n")
    }

    static func headers(_ value: Value) -> String {
        values(value).map { name, value in
            "\(name): "
                + outcome {
                    var fields: HTTPFields = [:]
                    try converter.setHeaderFieldAsURI(in: &fields, name: "x-a", value: value)
                    return fields.map { "\($0.name.canonicalName) \($0.value.debugDescription)" }.joined(separator: "; ")
                }
        }.joined(separator: "\n")
    }

    static func form(_ value: Value) throws -> String {
        var fields: HTTPFields = [:]
        let body = try converter.setRequiredRequestBodyAsURLEncodedForm(value, headerFields: &fields, contentType: "application/x-www-form-urlencoded")
        return try waited { try await String(collecting: body, upTo: 1_000_000).debugDescription }
    }
}
