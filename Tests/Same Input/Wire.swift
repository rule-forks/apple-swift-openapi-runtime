extension Input {
    static let wirePieces = [
        "a", "b", "key", "1", "true", "-1.5", "=", "&", ",", "[", "]", "+", " ", ";", "?", "#", "/", "é", "\u{301}", "\u{1F600}",
        "%20", "%2B", "%25", "%26", "%3D", "%2C", "%5B", "%5D", "%41", "%c3%a9", "%C3", "%A9", "%FF", "%00", "%E2%80%A8", "%F0%9F%98%80", "%ED%A0%80", "%C0%AF",
        "%", "%4", "%G1", "%1G", "%%", "% 1",
    ]

    static func wire(_ random: inout Random) -> String {
        if random.chance(40) {
            var pairs: [String] = []
            for _ in 0..<random.number(1...4) {
                let key = random.pick(["a", "a", "b", "key", "a%5Bb%5D", "a[b]", "a[", "%61", "", "a+b"])
                let separator = random.pick(["=", "=", "=", "", "=="])
                pairs.append(key + separator + (0..<random.number(0...3)).map { _ in random.pick(wirePieces) }.joined())
            }
            return pairs.joined(separator: random.pick(["&", "&", ",", "&&"]))
        }
        return (0..<random.number(0...10)).map { _ in random.pick(wirePieces) }.joined()
    }
}
