import Graphs
import PropertyBased
import Testing

@Suite(.replaySeed)
struct IterativeReplayProperties {
    @Test func singlePassSearchesReachEveryVertexWithinTheHopLimit() async {
        await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, Gen.int(in: 0 ... 5)) { spec, a, limit in
            let source = a % spec.vertexCount
            let hops = spec.hops(from: source)
            let expected = Set(spec.vertices.filter { hops[$0].map { $0 <= limit } ?? false })

            let iterative = SinglePassGraph(spec)
            let visits = iterative.search(from: source, using: .iterativelyDeepeningDFS(maxDepth: UInt(limit)))
            let reached = visits.map(\.currentVertex)
            #expect(Set(reached) == expected)
            #expect(reached.count == expected.count)
            #expect(!iterative.reopened)

            let bounded = SinglePassGraph(spec)
            let result = bounded.traverse(from: source, using: .dfs().withinDepth(UInt(limit), revisiting: .whenShallower))
            #expect(Set(result.vertices) == expected)
            #expect(!bounded.reopened)
        }
    }
}
