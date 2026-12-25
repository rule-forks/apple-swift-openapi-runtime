extension Input {
    static func records(_ random: inout Random) -> [UInt8] {
        let pieces: [[UInt8]] = [
            Array("{\"a\":1}".utf8), Array("{}".utf8), Array("a".utf8), Array(" ".utf8), Array("é".utf8), [0xFF], [0],
            [0x0A], [0x0A], [0x0A, 0x0A], [0x0D], [0x0D, 0x0A], [0x1E], [0x1E], [0x1E, 0x1E],
        ]
        var bytes: [UInt8] = random.chance(60) ? [0x1E] : []
        for _ in 0..<random.number(0...12) { bytes += random.pick(pieces) }
        return bytes
    }

    static func name(_ random: inout Random) -> String {
        if random.chance(50) { return random.pick(["content-type", "Content-Disposition", "x-a", "A", "content-length"]) }
        let characters: [Unicode.Scalar] = [
            "a", "Z", "0", "!", "#", "$", "%", "&", "'", "*", "+", "-", ".", "^", "_", "`", "|", "~",
            "a", "a", "\"", "(", ")", ",", "/", ":", ";", "<", "=", ">", "?", "@", "[", "\\", "]", "{", "}", " ", "\t", "\r", "\n", "\u{0}", "\u{7F}", "é",
        ]
        var name = String.UnicodeScalarView()
        for _ in 0..<random.number(0...5) { name.append(random.pick(characters)) }
        return String(name)
    }

    static func multipart(_ random: inout Random) -> [UInt8] {
        var text = random.chance(5) ? "preamble\r\n" : ""
        text += "--B\r\n"
        for part in 0..<random.number(1...3) {
            if part > 0 { text += "\r\n--B\r\n" }
            for _ in 0..<random.number(0...3) {
                text += name(&random)
                text += random.pick([":", ": ", ":  ", " :", ""])
                text += random.pick(["", "text/plain", "form-data; name=\"a\"", "a b ", "é", "a:b"])
                text += random.pick(["\r\n", "\r\n", "\r\n", "\n", " \r\n"])
            }
            text += "\r\n" + random.pick(["", "body", "a\r\nb", "--B", "\r\n--", "é"])
        }
        text += random.pick(["\r\n--B--", "\r\n--B--\r\n", "\r\n--B--\r\nepilogue", "\r\n--B", ""])
        var bytes = Array(text.utf8)
        if random.chance(20), !bytes.isEmpty {
            let place = random.number(0...(bytes.count - 1))
            switch random.number(0...2) {
            case 0: bytes.remove(at: place)
            case 1: bytes.insert(random.pick([0x0D, 0x0A, 0x2D, 0x3A, 0x20, 0xFF]), at: place)
            default: bytes.removeSubrange(place...)
            }
        }
        return bytes
    }
}
