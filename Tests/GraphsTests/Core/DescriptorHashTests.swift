import Testing

@testable import Graphs

struct DescriptorHashTests {
    /// The buckets a table with linear probing visits to insert these numbers, per number.
    private func averageProbes(_ numbers: [Int], scale: Int, seed: Int) -> (average: Double, order: [Int]) {
        var buckets: [Int?] = Array(repeating: nil, count: 1 << scale)
        var probes = 0
        for number in numbers {
            var bucket = descriptorHash(number, seed: seed) & (buckets.count - 1)
            probes += 1
            while buckets[bucket] != nil {
                bucket = (bucket + 1) & (buckets.count - 1)
                probes += 1
            }
            buckets[bucket] = number
        }
        return (Double(probes) / Double(numbers.count), buckets.compactMap(\.self))
    }

    /// Dense numbers, regular gaps, negative numbers and the row starts of a table.
    private static let patterns: [[Int]] = [
        Array(0 ..< 3_000), (0 ..< 3_000).map { $0 * 16 }, (0 ..< 3_000).map { $0 * 1_000 }, (0 ..< 3_000).map { $0 << 16 },
        (0 ..< 3_000).map { -$0 }, (0 ..< 3_000).map { ($0 / 50) << 16 + $0 % 50 },
    ]

    @Test(arguments: patterns)
    func regularNumbersSpreadOverTheTable(numbers: [Int]) {
        // Random hashes need 2.4 probes at this load. Chains grow with the table if the hash keeps a pattern.
        for seed in [0, 12, 0x5b40] {
            #expect(averageProbes(numbers, scale: 12, seed: seed).average < 4)
        }
    }

    @Test(arguments: patterns)
    func copyingInTableOrderDoesNotCluster(numbers: [Int]) {
        // A table hands over its elements by bucket. They must not land next to each other in a smaller one.
        let order = averageProbes(numbers, scale: 12, seed: 12).order
        #expect(averageProbes(Array(order.prefix(1_500)), scale: 11, seed: 11).average < 4)
        #expect(averageProbes(order, scale: 12, seed: 0x5b40).average < 4)
    }

    private func expectOneShotHash<Descriptor: Hashable>(_ descriptors: some Sequence<Descriptor>, equalTo copies: some Sequence<Descriptor>) {
        let descriptors = Array(descriptors)
        let copies = Array(copies)
        #expect(descriptors.count > 1)
        #expect(descriptors.map { $0._rawHashValue(seed: 7) } == copies.map { $0._rawHashValue(seed: 7) })
        #expect(Set(descriptors.map { $0._rawHashValue(seed: 7) }).count == descriptors.count)
        #expect(descriptors.first?._rawHashValue(seed: 7) != descriptors.first?._rawHashValue(seed: 8))
        #expect(Set(descriptors) == Set(copies.reversed()))
        // Values of other types that contain a descriptor still go through `hash(into:)`.
        #expect(descriptors.map(\.hashValue) == copies.map(\.hashValue))
    }

    private func path<Graph: MutableGraph>(_ graph: Graph) -> Graph {
        var graph = graph
        let vertices = (0 ..< 20).map { _ in graph.addVertex() }
        for (source, destination) in zip(vertices, vertices.dropFirst()) { graph.addEdge(from: source, to: destination) }
        return graph
    }

    @Test func descriptorsOfStoredGraphsHashOnce() {
        let list = path(AdjacencyList())
        expectOneShotHash(list.vertices(), equalTo: path(AdjacencyList()).vertices())
        expectOneShotHash(list.edges(), equalTo: path(AdjacencyList()).edges())
        #expect(list.vertices().map { $0._rawHashValue(seed: 7) } == (0 ..< 20).map { descriptorHash($0, seed: 7) })
        #expect(list.edges().map { $0._rawHashValue(seed: 7) } == (0 ..< 19).map { descriptorHash($0, seed: 7) })

        let matrix = path(AdjacencyMatrix())
        expectOneShotHash(matrix.vertices(), equalTo: path(AdjacencyMatrix()).vertices())
        expectOneShotHash(matrix.edges(), equalTo: path(AdjacencyMatrix()).edges())
        #expect(matrix.vertices().map { $0._rawHashValue(seed: 7) } == (0 ..< 20).map { descriptorHash($0, seed: 7) })
    }

    @Test func keyedEdgesHashTheirNumber() {
        var keyed: KeyedGraph<String, Int, Int> = KeyedGraph(vertices: 0 ..< 20) { String($0) }
        for vertex in 1 ..< 20 { keyed.addEdge(from: String(vertex - 1), to: String(vertex), value: vertex) }
        expectOneShotHash(keyed.edges(), equalTo: Array(keyed.edges()))
        #expect(keyed.edges().map { $0._rawHashValue(seed: 7) } == (0 ..< 19).map { descriptorHash($0, seed: 7) })
    }

    @Test func directionsOfAnUndirectedEdgeHashApart() {
        let list = path(AdjacencyList())
        let edges = list.edges().flatMap { [UndirectedGraphView<AdjacencyList>.EdgeDescriptor(base: $0, flipped: false), .init(base: $0, flipped: true)] }
        expectOneShotHash(edges, equalTo: Array(edges))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func gridCellsAndStepsHashTheirCoordinates() {
            let grid = GridGraph(width: 40, height: 30, allowedDirections: .all)
            expectOneShotHash(grid.vertices(), equalTo: GridGraph(width: 40, height: 30, allowedDirections: .all).vertices())
            expectOneShotHash(grid.edges(), equalTo: GridGraph(width: 40, height: 30, allowedDirections: .all).edges())
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
        @Test func edgesOfSpecializedStorageHashTheirNumber() {
            let expected = (0 ..< 19).map { descriptorHash($0, seed: 7) }
            let coo = path(StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage()))
            expectOneShotHash(coo.edges(), equalTo: Array(coo.edges()))
            #expect(coo.edges().map { $0._rawHashValue(seed: 7) } == expected)
            let csr = path(StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage()))
            expectOneShotHash(csr.edges(), equalTo: Array(csr.edges()))
            #expect(csr.edges().map { $0._rawHashValue(seed: 7) } == expected)
            let binary = path(StorageBackedAdjacencyList(edgeStorage: BinaryEdgeStore()))
            expectOneShotHash(binary.edges(), equalTo: Array(binary.edges()))
            #expect(Set(binary.edges().map { $0._rawHashValue(seed: 7) }) == Set(expected))
        }
    #endif
}
