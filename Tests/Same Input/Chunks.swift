struct Chunks: CustomStringConvertible {
    var bytes: [UInt8]
    var cuts: [Int]

    init(_ bytes: [UInt8], _ random: inout Random) {
        self.bytes = bytes
        var cuts: [Int] = []
        if random.chance(20) {
            cuts = Array(0...bytes.count)
        } else {
            for _ in 0..<random.number(0...5) { cuts.append(random.number(0...bytes.count)) }
            cuts.sort()
        }
        self.cuts = cuts
    }

    var description: String {
        "\(String(decoding: bytes, as: UTF8.self).debugDescription) \(bytes.count) bytes, cut at \(cuts)"
    }

    var pieces: [ArraySlice<UInt8>] {
        var pieces: [ArraySlice<UInt8>] = []
        var start = 0
        for cut in cuts {
            let end = min(max(cut, start), bytes.count)
            pieces.append(bytes[start..<end])
            start = end
        }
        pieces.append(bytes[start...])
        return pieces
    }

    var stream: AsyncStream<ArraySlice<UInt8>> {
        let pieces = pieces
        return AsyncStream { continuation in
            for piece in pieces { continuation.yield(piece) }
            continuation.finish()
        }
    }
}
