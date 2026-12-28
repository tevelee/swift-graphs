import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    @Test func louvainMovesTheFirstRequestedVertex() {
        let graph = InlineGraph(edges: [(0, 1), (1, 0)]).indexingIncomingEdges()
        // Either endpoint can profitably join the other. The resulting
        // partition is identical, so only the move reveals the pass order.
        for first in [0, 1] {
            var moved: [Int] = []
            let result = graph.communities(
                using: .louvain().ordered(using: .sorted { a, b in a == first && b != first }).observing { event in
                    if case .vertexMoved(let vertex, _) = event { moved.append(vertex) }
                }
            )
            #expect(result.communityCount == 1)
            #expect(moved == [first])
        }
    }

    @Test func welshPowellExaminesAnIsolateBeforeAssigningItsColor() {
        let graph = WeightedGraph<Int, Int>(vertices: [0]) {}
        var examined: [Int] = []
        var assignments: [Int] = []
        let result = graph.coloring(
            using: .welshPowell().observing { event in
                if case .vertexExamined(let vertex) = event { examined.append(vertex) }
                if case .colorAssigned(let vertex, _) = event {
                    #expect(examined.last == vertex)
                    assignments.append(vertex)
                }
            }
        )
        #expect(examined == [0])
        #expect(assignments == [0])
        #expect(result.colorCount == 1)
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    @Test func unsuccessfulCycleSearchExaminesEveryStart() {
        let graph = WeightedGraph<Int, Int>(vertices: [0, 1]) {}
        var backtracking: [Int] = []
        var heuristic: [Int] = []
        let first = graph.hamiltonian.cycle(using: .backtracking().observing(.vertexExamined) { backtracking.append($0) })
        let second = graph.hamiltonian.cycle(using: .heuristic().observing(.vertexExamined) { heuristic.append($0) })
        #expect(first == nil)
        #expect(second == nil)
        #expect(Set(backtracking) == [0, 1])
        #expect(Set(heuristic) == [0, 1])
    }

    @Test func backtrackingReportsTheEdgesOfTheChosenCandidate() {
        let graph = InlineGraph(edges: [(0, 2), (0, 1), (1, 2)])
        var examined: [SimpleEdge<Int>] = []
        let path = graph.hamiltonian.path(
            from: 0,
            using: .backtracking().orderingCandidates(by: <).observing { event in
                if case .edgeExamined(let edge) = event { examined.append(edge) }
            }
        )
        #expect(path?.vertices == [0, 1, 2])
        #expect(examined == path?.edges)
    }
#endif

@Test func iterativeTraversalKeepsDepthForItsPolicy() {
    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    let result = graph.traverse(
        from: 0,
        using: .iterativelyDeepeningDFS(maxDepth: 2).allowingTraversal { step in
            step.context.depth() < 1
        }
    )
    #expect(result.vertices == [0, 1])
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    @Test func oreStillChecksTheMissingDirectionOfAOneWayPair() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)]).indexingIncomingEdges()
        var adjacent: [Bool] = []
        let satisfies = graph.hamiltonian.satisfiesOre(
            using: .standard().observing { event in
                if case .vertexPairChecked(_, _, let bothDirections) = event { adjacent.append(bothDirections) }
            }
        )
        #expect(!satisfies)
        #expect(adjacent == [false])
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func aCostlierContinuationOfTheGoalIsNotAnOptimalEdge() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        var destinations: [Int] = []
        let paths = graph.allShortestPaths(
            from: 0,
            to: 1,
            using: .backtrackingDijkstra(weight: .uniform(UInt(1))).observing { event in
                if case .edgeFoundOnShortestPath(let edge) = event { destinations.append(edge.destination) }
            }
        )
        #expect(paths.map(\.vertices) == [[0, 1]])
        #expect(destinations == [1])
    }
#endif
