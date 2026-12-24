import Foundation
import OpenAPIRuntime
import Testing

@Suite
struct `JSON Records Tests` {

    @Test(arguments: [
        ("", []),
        ("\n", [""]),
        ("a\n", ["a"]),
        ("a\nb", ["a", "b"]),
        ("a\r\n\n\nb\n", ["a\r", "", "", "b"]),
    ])
    func `Lines are the same however the bytes are cut`(_ text: String, _ expected: [String]) async throws {
        for chunks in cuts(of: text) {
            let lines = JSONLinesDeserializationSequence(upstream: stream(chunks))
            #expect(try await strings(lines) == expected)
        }
    }

    @Test(arguments: [
        ("", []),
        ("\u{1E}", []),
        ("\u{1E}a\n", ["a\n"]),
        ("\u{1E}\u{1E}a\n\u{1E}\u{1E}\u{1E}b", ["a\n", "b"]),
        ("\u{1E}a\nb\n\u{1E}\n", ["a\nb\n", "\n"]),
    ])
    func `Records are the same however the bytes are cut`(_ text: String, _ expected: [String]) async throws {
        for chunks in cuts(of: text) {
            let records = JSONSequenceDeserializationSequence(upstream: stream(chunks))
            #expect(try await strings(records) == expected)
        }
    }

    @Test
    func `A sequence without its first separator fails each time it is asked`() async throws {
        var iterator = JSONSequenceDeserializationSequence(upstream: stream([[], [0x61, 0x1E], [0x62]])).makeAsyncIterator()
        for _ in 0..<2 {
            do {
                _ = try await iterator.next()
                Issue.record("No error")
            } catch {
                #expect(
                    error.localizedDescription
                        == "Missing an initial <RS> character, the bytes might not be a JSON Sequence."
                )
            }
        }
    }

    @Test
    func `After its end a sequence stays ended`() async throws {
        var lines = JSONLinesDeserializationSequence(upstream: stream([[0x61]])).makeAsyncIterator()
        #expect(try await lines.next() == [0x61])
        #expect(try await lines.next() == nil)
        #expect(try await lines.next() == nil)
    }

    @Test
    func `Written values are read back`() async throws {
        let values = [["a": 1], ["b": 2], [:]]
        let source = AsyncStream<[String: Int]> { continuation in
            for value in values { continuation.yield(value) }
            continuation.finish()
        }
        var read: [[String: Int]] = []
        for try await value in source.asEncodedJSONSequence().asDecodedJSONSequence(of: [String: Int].self) {
            read.append(value)
        }
        #expect(read == values)
    }
}

extension `JSON Records Tests` {

    func stream(_ chunks: [ArraySlice<UInt8>]) -> AsyncStream<ArraySlice<UInt8>> {
        AsyncStream { continuation in
            for chunk in chunks { continuation.yield(chunk) }
            continuation.finish()
        }
    }

    func cuts(of text: String) -> [[ArraySlice<UInt8>]] {
        let bytes = Array(text.utf8)
        return (0...bytes.count).map { [bytes[..<$0], bytes[$0...]] } + [bytes.indices.map { bytes[$0...$0] }]
    }

    func strings<Sequence: AsyncSequence>(
        _ sequence: Sequence
    ) async throws -> [String] where Sequence.Element == ArraySlice<UInt8> {
        var strings: [String] = []
        for try await bytes in sequence { strings.append(String(decoding: bytes, as: UTF8.self)) }
        return strings
    }
}
