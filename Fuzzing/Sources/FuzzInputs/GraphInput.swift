import GraphChecks

/// The byte layout stays stable so artifacts captured by earlier campaigns still replay.
package struct GraphInput {
    package let graph: GraphSpec
    package let source: Int
    package let target: Int

    package init(_ example: PathExample) {
        graph = example.graph
        source = example.source
        target = example.target
    }

    package init?(_ bytes: UnsafeRawBufferPointer) {
        guard bytes.count >= 2 else { return nil }
        let count = 1 + Int(bytes[0] % 14)
        source = Int(bytes[1]) % count
        target = Int(bytes[1] >> 4) % count
        let magnitudes = [0, 1, 2, 3, 5, 9, 100, 65_536, 1 << 40, Int.max >> 6]
        var arcs: [Arc] = []
        var i = 2
        while i + 2 < bytes.count && arcs.count < 48 {
            // Path sums remain exact in Double. Preserve the full magnitude for capacity stress.
            let value = magnitudes[Int(bytes[i + 2]) % magnitudes.count]
            arcs.append(Arc(source: Int(bytes[i]) % count, target: Int(bytes[i + 1]) % count, weight: min(value, 1 << 40), capacity: value))
            i += 3
        }
        graph = GraphSpec(vertexCount: count, arcs: arcs)
    }
}
