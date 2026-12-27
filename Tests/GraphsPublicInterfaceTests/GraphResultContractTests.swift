import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func restoredHierarchyUnpacksTheCheaperOfTwoShortcuts() {
        typealias Network = KeyedGraph<Int, NoValue, UInt>
        var graph = Network()
        for vertex in 0 ... 8 { graph.addVertex(vertex) }
        for source in 0 ..< 6 { graph.addEdge(from: source, to: source + 1, value: 1) }
        graph.addEdge(from: 0, to: 7, value: 5)
        graph.addEdge(from: 7, to: 6, value: 5)
        graph.addEdge(from: 6, to: 8, value: 1)

        // Contract 7 first. The six-hop chain lies beyond the witness
        // search limit. Contracting the chain then improves the same pair.
        let weight = CostDefinition<Network, UInt>.value { $0 }
        // The last edge forces unpacking the improved shortcut inside 0 → 8.
        let order = [7, 1, 2, 3, 4, 5, 6, 0, 8]
        let ranks = Dictionary(uniqueKeysWithValues: zip(order, order.indices))
        let hierarchy = graph.contractionHierarchy(weight: weight, vertexRank: { ranks[$0]! })
        let snapshot = hierarchy.snapshot()
        let restored = ContractionHierarchy.restore(from: snapshot, graph: graph, weight: weight)
        for index in [hierarchy, restored] {
            #expect(index.shortestDistance(from: 0, to: 8) == 7)
            #expect(index.shortestPath(from: 0, to: 8)?.vertices == Array(0 ... 6) + [8])
        }
    }
#endif

@Test func minimumCutEqualityIgnoresOrderButIncludesCrossingEdges() {
    typealias Cut = MinimumCutResult<Int, Int, Int>
    let cut = Cut(cutWeight: 3, partitionA: [0], partitionB: [1, 2], cutEdges: [7, 8])
    #expect(cut == Cut(cutWeight: 3, partitionA: [0], partitionB: [1, 2], cutEdges: [8, 7]))
    #expect(cut != Cut(cutWeight: 3, partitionA: [0], partitionB: [1, 2], cutEdges: [7, 9]))
    #expect(cut != Cut(cutWeight: 3, partitionA: [0, 1], partitionB: [2], cutEdges: [7, 8]))
    #expect(cut != Cut(cutWeight: 4, partitionA: [0], partitionB: [1, 2], cutEdges: [7, 8]))
}

@Test func minimumCutEqualityCountsEachOccurrenceOfEachDescriptor() {
    func cut(_ edges: [Int]) -> MinimumCutResult<Int, Int, Int> {
        .init(cutWeight: 3, partitionA: [0], partitionB: [1, 2], cutEdges: edges)
    }
    let repeated = cut([7, 7, 8])
    #expect(repeated == cut([8, 7, 7]))
    #expect(repeated != cut([7, 8, 8]))
    #expect(repeated != cut([7, 8]))
    #expect(repeated.isCutEdge(7) && repeated.isCutEdge(8))

    #expect(repeated.hashValue == cut([8, 7, 7]).hashValue)
    let counts = [repeated: 2, cut([7, 8, 8]): 1]
    #expect(counts[cut([8, 7, 7])] == 2)
    #expect(counts[cut([8, 8, 7])] == 1)
    #expect(counts[cut([7, 8])] == nil)
}

@Test func generationKeysRetainBatchOrderAndDistinguishCycles() {
    typealias Schedule = TopologicalGenerationsResult<Int>
    let plan = Schedule.generations([[1, 2], [3]])
    let schedules: Set<Schedule> = [plan, .cycle([1, 2, 3])]
    #expect(schedules.contains(.generations([[1, 2], [3]])))
    #expect(!schedules.contains(.generations([[2, 1], [3]])))
    #expect(!schedules.contains(.generations([[1], [2, 3]])))
    #expect(schedules.contains(.cycle([1, 2, 3])))
    #expect(!schedules.contains(.generations([[1, 2, 3]])))
}

#if compiler(>=6.2) && (os(macOS) || os(Linux)) && (!GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS)
    @Test func negativeLinkStrengthIsRejected() async {
        await #expect(processExitsWith: .failure) {
            let graph = InlineGraph(edges: [(0, 1)])
            _ = graph.centrality(using: .pageRank().weighted(by: .edge { _ in -1 }))
        }
    }
#endif

@Test func articulationPointEqualityComparesBothSets() {
    typealias Result = ArticulationPointsResult<Int, Int>
    let cut = Result(cutVertices: [1], bridges: [7, 8])
    #expect(cut == Result(cutVertices: [1], bridges: [8, 7]))
    #expect(cut != Result(cutVertices: [2], bridges: [7, 8]))
    #expect(cut != Result(cutVertices: [1], bridges: [8]))
    let saved = [cut: "network"]
    #expect(saved[Result(cutVertices: [1], bridges: [8, 7])] == "network")
}
