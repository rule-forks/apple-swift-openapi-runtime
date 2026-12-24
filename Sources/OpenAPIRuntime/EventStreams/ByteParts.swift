import Byte
import Stream

struct ByteParts {

    private var parts: Stream.Parts

    private var buffer: [UInt8] = []

    private var start = 0

    private var isEnded = false

    init(separator: UInt8, keepsEmpty: Bool) {
        self.parts = Stream.Parts(separators: [[Byte(bitPattern: separator)]], empty: keepsEmpty ? .kept : .dropped)
    }
}

extension ByteParts {

    @concurrent mutating func first<Source: AsyncIteratorProtocol>(
        from source: inout Source
    ) async throws -> UInt8? where Source.Element == ArraySlice<UInt8> {
        while start == buffer.count {
            guard try await fetch(from: &source) else { return nil }
        }
        return buffer[start]
    }

    @concurrent mutating func next<Source: AsyncIteratorProtocol>(
        from source: inout Source
    ) async throws -> ArraySlice<UInt8>? where Source.Element == ArraySlice<UInt8> {
        while !isEnded {
            if let part = split() { return part }
            guard try await fetch(from: &source) else { return last() }
        }
        return nil
    }

    @concurrent private mutating func fetch<Source: AsyncIteratorProtocol>(
        from source: inout Source
    ) async throws -> Bool where Source.Element == ArraySlice<UInt8> {
        guard !isEnded, let chunk = try await source.next() else {
            isEnded = true
            return false
        }
        buffer.removeSubrange(..<start)
        start = 0
        buffer.append(contentsOf: chunk)
        return true
    }

    private mutating func split() -> ArraySlice<UInt8>? {
        while true {
            let decoded = buffer.span.extracting(start...).bytes { rest in parts.decode(rest) }
            switch decoded {
            case .message(let part, let consumed):
                start += consumed
                return ArraySlice(part.bytes.map(\.bitPattern))

            case .skipped(let consumed): start += consumed

            case .more(let consumed):
                start += consumed
                return nil
            }
        }
    }

    private func last() -> ArraySlice<UInt8>? {
        start == buffer.count ? nil : buffer[start...]
    }
}
