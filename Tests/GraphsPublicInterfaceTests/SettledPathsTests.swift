import Graphs
import Testing

@Test func bfsResumesOnlyWhenNeeded() {
    var visits: [Int] = []
    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    let index = graph.search(from: 0, using: .bfs().observing(.vertexExamined) { visits.append($0) }).settledPaths()
    #expect(visits.isEmpty && !index.hasReached(0))
    #expect(index[1] == 1 && visits == [0, 1])
    #expect(index.path(to: 0, in: graph)?.vertices == [0] && visits == [0, 1])
    #expect(index.path(to: 2, in: graph)?.vertices == [0, 1, 2])
    #expect(index[3] == nil && index[4] == nil && visits == [0, 1, 2])
}
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func finalizesOnlySettledVertices() {
        let graph = InlineGraph(edges: [(0, 2), (0, 1), (1, 2), (2, 3)])
        let index = graph.search(from: 0, using: .dijkstra(weight: .edge { $0.source == 0 && $0.destination == 2 ? UInt(45) : 10 })).settledPaths()
        #expect(index[1] == 10 && !index.hasReached(2))
        #expect(index[2] == 20 && index.path(to: 2, in: graph)?.vertices == [0, 1, 2])
        #expect(!index.hasReached(3))
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func incrementalCostsAgreeWithAllThreeVertexNetworks() {
        // Each directed non-loop edge is absent, free or costs one. Compute an independent closure.
        for code in 0 ..< 729 {
            var digits = code
            var costs = [[0, 99, 99], [99, 0, 99], [99, 99, 0]]
            for a in 0 ..< 3 {
                for b in 0 ..< 3 where a != b {
                    let state = digits % 3
                    digits /= 3
                    if state > 0 { costs[a][b] = state - 1 }
                }
            }
            let graph = InlineGraph(vertices: 0 ..< 3) { a in (0 ..< 3).filter { $0 != a && costs[a][$0] < 99 } }
            var expected = costs
            for k in 0 ..< 3 {
                for i in 0 ..< 3 {
                    for j in 0 ..< 3 {
                        expected[i][j] = min(expected[i][j], expected[i][k] + expected[k][j])
                    }
                }
            }
            for start in 0 ..< 3 {
                let paths = graph.search(from: start, using: .dijkstra(weight: .edge { UInt(costs[$0.source][$0.destination]) })).settledPaths()
                for end in [2, 0, 1] {
                    let answer = expected[start][end] == 99 ? nil : UInt(expected[start][end])
                    #expect(paths[end] == answer, "network \(code), from \(start) to \(end)")
                    let total = paths.path(to: end, in: graph)?.edges.reduce(UInt(0)) { $0 + UInt(costs[$1.source][$1.destination]) }
                    #expect(total == answer)
                }
            }
        }
    }
#endif

@Test func boundBreadthFirstQueriesShareOneIterator() {
    var visits: [Int] = []
    let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
    let index = graph.search(from: 0, using: .bfs().observing(.vertexExamined) { visits.append($0) }).settledPaths()
    #expect(index.distance(to: 1) == 1)
    #expect(visits == [0, 1])
    #expect(index.path(to: 2)?.vertices == [0, 1, 2])
    #expect(visits == [0, 1, 2])
    #expect(index.path(to: 0)?.edges.isEmpty == true)
    #expect(index.distance(to: 1) == 1)
    #expect(visits == [0, 1, 2])
    #expect(index.path(to: 4) == nil)
    #expect(index.distance(to: 3) == 3)
    #expect(visits == [0, 1, 2, 3])
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func observedDijkstraResumesWithItsTentativeDistances() {
        var visits: [Int] = []
        let graph = InlineGraph(edges: [(0, 2), (0, 1), (1, 2), (2, 3)])
        let index = graph.search(
            from: 0,
            using: .dijkstra(weight: .edge { $0.source == 0 && $0.destination == 2 ? UInt(45) : 10 })
                .observing(.vertexExamined) { visits.append($0) }
        ).settledPaths()
        #expect(index.distance(to: 1) == 10)
        #expect(visits == [0, 1])
        #expect(index.path(to: 2)?.vertices == [0, 1, 2])
        #expect(index.distance(to: 2) == 20)
        #expect(visits == [0, 1, 2])
        #expect(index.path(to: 3)?.vertices == [0, 1, 2, 3])
        #expect(visits == [0, 1, 2, 3])
    }
#endif
