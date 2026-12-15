import Graphs
import Testing

@Test func savedBFSPredecessorsAreReusable() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4), (5, 4)])
    let single = graph.shortestPaths(from: 0, using: .bfs())
    let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
    #expect(saved.isComplete)
    #expect(saved.distances == single.distances)
    #expect(Set(saved.predecessors[3, default: []].map(\.source)) == [1, 2])
    #expect(saved.distance(to: 4) == .finite(3))
    #expect(saved.distance(to: 5) == .infinite)
    #expect(saved.distance(to: 99) == nil)
    #expect(saved.path(to: 4, in: graph)?.vertices == single.path(to: 4, in: graph)?.vertices)
    #expect(saved.allPaths(to: 4, in: graph).count == 2)
    #expect(saved.allPaths(to: 3, in: graph).count == 2)
    #expect(saved.allPaths(to: 0, in: graph).map(\.vertices) == [[0]])
    #expect(saved.allPaths(to: 5, in: graph).isEmpty)
    #expect(saved.path(to: 5, in: graph) == nil)
}

@Test func savedBFSRespectsPoliciesAndRejectsAnInterruptedLevel() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3)])
    let limited = graph.shortestPaths(from: 0, using: .bfs().stoppingAfterExpanding(2).recordingAllPredecessors())
    #expect(!limited.isComplete)
    #expect(limited.distances.isEmpty && limited.predecessors.isEmpty)
    #expect(limited.path(to: 0, in: graph) == nil)
    #expect(limited.allPaths(to: 3, in: graph).isEmpty)
    let filtered = graph.shortestPaths(from: 0, using: .bfs().allowingTraversal { from, to in from != 2 || to != 3 }.recordingAllPredecessors())
    #expect(filtered.allPaths(to: 3, in: graph).map(\.vertices) == [[0, 1, 3]])
    let nearby = graph.shortestPaths(from: 0, using: .bfs().withinHops(1).recordingAllPredecessors())
    #expect(nearby.isComplete)
    #expect(nearby.distance(to: 3) == .infinite)
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func optimalIncomingEdgesKeepParallelTiesAndDropReplacedLabels() {
        let graph = WeightedGraph<Int, UInt>(vertices: [5]) {
            (0, 1, 7)
            (0, 2, 1)
            (2, 1, 1)
            (2, 1, 1)
            (0, 3, 2)
            (1, 3, 0)
            (3, 1, 0)
            (1, 4, 1)
        }
        let stored = DijkstraSearch<WeightedGraph<Int, UInt>, UInt>(weight: .value).recordingAllPredecessors()
        let saved = graph.shortestPaths(from: 0, using: .dijkstra(weight: .value).recordingAllPredecessors())
        let uniform = graph.shortestPaths(from: 0, using: .uniformCostSearch(weight: .value).recordingAllPredecessors())
        let normal = graph.shortestPaths(from: 0, using: .dijkstra(weight: .value))
        for result in [saved, uniform, graph.shortestPaths(from: 0, using: stored)] {
            #expect(result.isComplete)
            #expect(result.distances == normal.distances)
            let edges = result.predecessors[1, default: []]
            #expect(edges.map { graph[$0] }.sorted() == [0, 1, 1])
            #expect(Set(edges).count == 3)
            #expect(result.predecessors[3]?.count == 2)
            #expect(result.distance(to: 5) == .infinite)
            #expect(result.allPaths(to: 5, in: graph).isEmpty)
            let paths = result.allPaths(to: 4, in: graph)
            #expect(paths.count == 3)
            #expect(Set(paths.map(\.vertices)) == [[0, 2, 1, 4], [0, 3, 1, 4]])
            #expect(result.path(to: 4, in: graph)?.edges == paths.first?.edges)
            #expect(result.allPaths(to: 3, in: graph).count == 3)
        }
        let capped = graph.shortestPaths(from: 0, using: .dijkstra(weight: .value).withinCost(2).recordingAllPredecessors())
        #expect(capped.distance(to: 4) == .infinite)
        #expect(capped.predecessors[4] == nil)
        let partial = graph.shortestPaths(from: 0, using: .dijkstra(weight: .value).stoppingAfterExpanding(2).recordingAllPredecessors())
        #expect(!partial.isComplete && partial.predecessors.isEmpty && partial.distances.isEmpty)
    }

    @Test func savedBucketsKeepTiesAcrossZeroCostCycles() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 0)
            (1, 0, 0)
            (0, 2, 0)
            (1, 2, 0)
            (2, 1, 0)
            (2, 3, 1)
        }
        let dial = graph.shortestPaths(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .value).recordingAllPredecessors())
        let deque = graph.shortestPaths(from: 0, using: .zeroOneBFS(weight: .value).recordingAllPredecessors())
        for result in [dial, deque] {
            #expect(result.predecessors[0] == nil)
            #expect(result.predecessors[1]?.count == 2)
            #expect(result.predecessors[2]?.count == 2)
            #expect(result.path(to: 0, in: graph)?.vertices == [0])
            #expect(result.allPaths(to: 3, in: graph).count == 2)
            #expect(result.distance(to: 3) == .finite(1))
        }
    }

    @Test func savingTiesDoesNotEnumeratePathsOrRepeatSearches() {
        // Each layer doubles the number of paths. The final vertex has 2^50 routes.
        var graph = WeightedGraph<Int, UInt>(vertices: Array(0 ... 50)) {}
        for vertex in 0 ..< 50 {
            graph.addEdge(from: vertex, to: vertex + 1, value: 1)
            graph.addEdge(from: vertex, to: vertex + 1, value: 1)
        }
        var visited: [Int] = []
        var emitted = 0
        let saved = graph.shortestPaths(
            from: 0,
            using: .dijkstra(weight: .value).recordingAllPredecessors().observing { event in
                if case .vertexExamined(let vertex) = event { visited.append(vertex) }
                if case .pathFound = event { emitted += 1 }
            }
        )
        #expect(visited == Array(0 ... 50))
        #expect(emitted == 0)
        #expect(saved.predecessors.values.reduce(0) { $0 + $1.count } == 100)
        #expect(saved.distance(to: 50) == .finite(50))
        #expect(saved.path(to: 50, in: graph)?.vertices == Array(0 ... 50))
        #expect(saved.allPaths(to: 2, in: graph).count == 4)
        #expect(visited.count == 51 && emitted == 0)

        visited.removeAll()
        let first = graph.allShortestPaths(
            from: 0,
            to: 1,
            using: .dijkstra(weight: .value).recordingAllPredecessors().observing(.vertexExamined) { visited.append($0) }
        )
        #expect(first.count == 2)
        #expect(visited == [0, 1])
    }
#endif
