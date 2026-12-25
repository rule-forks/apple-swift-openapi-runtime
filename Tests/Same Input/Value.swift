import Foundation

struct Value: Codable {
    var text: String
    var list: [String]
    var dictionary: [String: String]
    var int: Int
    var double: Double
    var flag: Bool

    init(_ random: inout Random) {
        text = Value.string(&random)
        list = (0..<random.number(0...3)).map { _ in Value.string(&random) }
        var dictionary: [String: String] = [:]
        for _ in 0..<random.number(0...3) { dictionary[Value.string(&random)] = Value.string(&random) }
        self.dictionary = dictionary
        int = random.pick([0, 1, -1, 7, 1_000_000, .max, .min])
        double = random.pick([0, -0.5, 1.5, 1e300, 1e-7, .infinity, -.infinity, .nan])
        flag = random.chance(50)
    }

    static let characters: [Unicode.Scalar] = [
        "a", "b", "Z", "0", "9", "-", ".", "_", "~", " ", "+", "%", "&", "=", ",", ";", "?", "#", "/", "\\", ":", "@", "[", "]", "{", "}", "|", "^", "`", "\"", "'", "<", ">",
        "!", "$", "(", ")", "*", "\t", "\n", "\r", "\u{0}", "\u{7F}", "é", "\u{301}", "日", "\u{85}", "\u{A0}", "\u{2028}", "\u{FEFF}", "\u{FFFD}", "\u{1F600}",
    ]

    static func string(_ random: inout Random) -> String {
        if random.chance(25) { return random.pick(["", "a", "key", "two words", "100% a+b", "%41", "a=b&c=d", "x,y", "a[b]", "..", "true", "1.5"]) }
        var scalars = String.UnicodeScalarView()
        for _ in 0..<random.number(1...8) { scalars.append(random.pick(characters)) }
        return String(scalars)
    }
}
