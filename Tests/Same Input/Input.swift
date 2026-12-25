struct Input {
    var value: Value
    var wire: String
    var records: Chunks
    var parts: Chunks

    init(_ random: inout Random) {
        value = Value(&random)
        wire = Input.wire(&random)
        records = Chunks(Input.records(&random), &random)
        parts = Chunks(Input.multipart(&random), &random)
    }

    var text: String {
        "value: \(value)\nwire: \(wire.debugDescription)\nrecords: \(records)\nparts: \(parts)"
    }
}
