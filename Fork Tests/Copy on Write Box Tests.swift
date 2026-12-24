@_spi(Generated) import OpenAPIRuntime
import Testing

@Suite
struct `Copy on Write Box Tests` {

    @Test
    func `A changed copy leaves the original as it was`() {
        let original = CopyOnWriteBox(value: [1, 2])
        var copy = original
        copy.value.append(3)
        #expect(original.value == [1, 2])
        #expect(copy.value == [1, 2, 3])
        #expect(copy != original)
        copy.value.removeLast()
        #expect(copy == original)
        #expect(copy.hashValue == original.hashValue)
    }
}
