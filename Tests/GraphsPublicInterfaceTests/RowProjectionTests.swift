import Graphs
import Testing

@Test func repeatedBFSExposesReusableRows() {
    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    let pairs = graph.shortestPathsForAllPairs(using: .bfs().allPairs())
    #expect(pairs.shortestPaths(from: 1)?.bound(to: graph).path(to: 2)?.vertices == [1, 2])
    #expect(pairs.shortestPaths(from: 2)?.distance(to: 0) == .infinite)
    #expect(pairs.shortestPaths(from: 4) == nil)
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func signedStrategiesChooseFinalMatchesAndReuseRows() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 2)
            (0, 2, 4)
            (2, 3, -6)
        }
        let goal = { (v: Int) in v == 1 || v == 3 }
        let costs = graph.shortestDistances(from: 0, using: .bellmanFord(weight: .value))
        #expect(costs == [0: 0, 1: 2, 2: 4, 3: -2])
        #expect(costs == graph.shortestDistances(from: 0, using: .spfa(weight: .value)))
        #expect(graph.shortestPath(from: 0, until: goal, using: .bellmanFord(weight: .value))?.vertices == [0, 2, 3])
        #expect(graph.shortestPath(from: 0, until: goal, using: .spfa(weight: .value))?.vertices == [0, 2, 3])
        let tables = [
            graph.shortestPathsForAllPairs(using: .bellmanFord(weight: .value).allPairs()),
            graph.shortestPathsForAllPairs(using: .spfa(weight: .value).allPairs()),
            graph.shortestPathsForAllPairs(using: .johnson(weight: .value)),
            graph.shortestPathsForAllPairs(using: .floydWarshall(weight: .value)),
        ]
        for table in tables {
            let row = table.shortestPaths(from: 0)
            #expect(row?.closestVertex(where: goal) == 3)
            #expect(row?.shortestDistance(where: goal) == -2)
            #expect(row?.bound(to: graph).shortestPath(where: goal)?.vertices == [0, 2, 3])
            #expect(row?.closestVertex(where: { _ in false }) == nil)
            for u in graph.vertices() {
                for v in graph.vertices() {
                    let paths = table.shortestPaths(from: u)
                    #expect(paths?.distance(to: v) == table.distance(from: u, to: v))
                    #expect(paths?.path(to: v, in: graph)?.vertices == table.path(from: u, to: v, in: graph)?.vertices)
                }
            }
        }
        let cycle = WeightedGraph<Int, Int> {
            (0, 1, -2)
            (1, 0, 1)
        }
        #expect(cycle.shortestPath(from: 0, until: goal, using: .bellmanFord(weight: .value)) == nil)
        #expect(cycle.shortestDistances(from: 0, using: .spfa(weight: .value)).isEmpty)
    }
#endif
