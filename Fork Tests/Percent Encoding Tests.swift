import Foundation
@_spi(Generated) import OpenAPIRuntime
import Testing

@Suite
struct `Percent Encoding Tests` {

    let converter = Converter(configuration: Configuration())

    @Test
    func `Every ASCII character in a path is kept when unreserved and coded when not`() throws {
        let unreserved = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~".utf8)
        for byte in UInt8(0)...127 {
            let text = String(UnicodeScalar(byte))
            let hex = String(byte, radix: 16, uppercase: true)
            let expected = unreserved.contains(byte) ? text : "%" + (hex.count == 1 ? "0" : "") + hex
            #expect(try converter.renderedPath(template: "/{}", parameters: [text]) == "/" + expected)
        }
    }

    @Test(arguments: ["é", "e\u{301}", "日本", "👍🏽", "100% a+b", ""])
    func `A text in a path is read back`(_ text: String) throws {
        let path = try converter.renderedPath(template: "/{}", parameters: [text])
        let read = try converter.getPathParameterAsURI(in: ["x": path.dropFirst()], name: "x", as: String.self)
        #expect(Array(read.utf8) == Array(text.utf8))
    }

    @Test(arguments: ["%", "%4", "%GG", "%%41", "%4%1", "%FF"])
    func `A malformed text is read as Apple reads it`(_ text: String) throws {
        let read = try converter.getPathParameterAsURI(in: ["x": text[...]], name: "x", as: String.self)
        #expect(read.isEmpty)
    }
}
