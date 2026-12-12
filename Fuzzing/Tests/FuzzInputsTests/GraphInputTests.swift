import FuzzInputs
import Testing

@Test func decoderPreservesEdgeIDsAndBoundsOnlyPathWeights() throws {
    let bytes: [UInt8] = [2, 0x10, 0, 1, 9, 0, 1, 0, 1, 1, 4, 255]
    let input = try #require(bytes.withUnsafeBytes { GraphInput($0) })
    #expect(input.graph.vertexCount == 3)
    #expect(input.source == 1 && input.target == 1)
    #expect(input.graph.arcs.map(\.weight) == [1 << 40, 0, 5])
    #expect(input.graph.arcs.map(\.capacity) == [Int.max >> 6, 0, 5])
    #expect(input.graph.distances(from: 0) == [0, 0, nil])
    #expect(input.graph.bridges.isEmpty)
}

@Test func decoderRejectsShortHeadersAndLimitsWork() {
    #expect([UInt8(0)].withUnsafeBytes { GraphInput($0) } == nil)
    let bytes = [UInt8](repeating: 13, count: 200)
    let input = bytes.withUnsafeBytes { GraphInput($0) }
    #expect(input?.graph.vertexCount == 14)
    #expect(input?.graph.arcs.count == 48)
}
