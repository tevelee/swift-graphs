#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct SPFAStorageTests {
        // Only a prefix of the vertex listing is reachable from zero.
        private struct Line: VertexListGraph, IncidenceGraph {
            let count: Int
            let reached: Int

            func vertices() -> Range<Int> { 0 ..< count }
            func outgoingEdges(of vertex: Int) -> Range<Int> {
                vertex ..< (vertex + 1 < reached ? vertex + 1 : vertex)
            }
            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? { edge + 1 }
        }

        @Test(arguments: [1, 32, 256, 257, 258, 1_024, 16_384])
        func predecessorStorageFollowsReachableVertices(reached: Int) {
            let graph = Line(count: 16_384, reached: reached)
            let row = graph.shortestPaths(from: 0, using: .spfa(weight: .uniform(1)))
            #expect(row.distances.count == graph.count)
            #expect(row.predecessors.count == reached - 1)
            let path = row.path(to: reached - 1, in: graph)
            #expect(path?.vertices == Array(0 ..< reached))
            #expect(row.distance(to: reached - 1) == .finite(reached - 1))
            if reached < graph.count {
                #expect(row.distance(to: reached) == .infinite)
            }
            // Leave room for dictionary rounding without fixing the growth policy.
            if reached <= 32 {
                #expect(row.predecessors.capacity < graph.count)
            }
        }
    }
#endif
