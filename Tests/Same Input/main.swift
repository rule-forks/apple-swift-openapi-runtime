Same(
    make: Input.init,
    show: \.text,
    causes: [],
    operations: [
        ("write paths", { Writing.paths($0.value) }),
        ("write queries", { Writing.queries($0.value) }),
        ("write header fields", { Writing.headers($0.value) }),
        ("write a form body", { try Writing.form($0.value) }),
        ("write and read back", { try Reading.back($0.value) }),
        ("read a path", { Reading.path($0.wire) }),
        ("read a query", { Reading.query($0.wire) }),
        ("read a header field", { Reading.header($0.wire) }),
        ("read a form body", { try Reading.form($0.wire) }),
        ("split into JSON lines", { try Reading.lines($0.records) }),
        ("split a JSON sequence", { try Reading.sequence($0.records) }),
        ("read multipart parts", { try Reading.multipart($0.parts) }),
    ]
).run()
