func outcome(_ body: () throws -> String) -> String {
    do { return "read \(try body())" } catch { return "error \(error)" }
}

func described(_ dictionary: [String: String]) -> String {
    "{" + dictionary.map { $0.key.debugDescription + ": " + $0.value.debugDescription }.sorted().joined(separator: ", ") + "}"
}

func described(_ value: Value) -> String {
    "\(value.text.debugDescription) \(value.list) \(described(value.dictionary)) \(value.int) \(value.double) \(value.flag)"
}
