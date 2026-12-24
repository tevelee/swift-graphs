import CompletionTesting
import Testing

@Suite(.completion(format: .signatures, origins: .conflicts, imports: ["Graphs"], record: .never))
struct AlgorithmCompletionTests {
    private func client(_ expression: String) -> String {
        "func test(_ graph: WeightedGraph<Int, UInt>) { _ = graph.\(expression) }"
    }

    @Test func shortestPath() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestPath(from: 0, to: 1, using: .1️⃣)")
        } matches: {
            """
            aStar(heuristic: Heuristic<EdgeValuedGraph & IncidenceGraph, AdditiveArithmetic & Comparable>) → ShortestPathAlgorithm
            aStar(heuristic: Heuristic<EdgeValuedGraph & IncidenceGraph, AdditiveArithmetic>, calculateTotalCost: (AdditiveArithmetic & Comparable, AdditiveArithmetic) -> Comparable) → ShortestPathAlgorithm
            aStar(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>, heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic & Comparable>) → ShortestPathAlgorithm
            aStar(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>, heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic>, calculateTotalCost: (AdditiveArithmetic & Comparable, AdditiveArithmetic) -> Comparable) → ShortestPathAlgorithm
            bellmanFord() → ShortestPathAlgorithm
            bellmanFord(weight: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → ShortestPathAlgorithm
            bfs() → ShortestPathAlgorithm
            bidirectionalBFS() → ShortestPathAlgorithm
            bidirectionalDijkstra() → ShortestPathAlgorithm
            bidirectionalDijkstra(weight: CostDefinition<BidirectionalGraph, NonnegativeWeight>) → ShortestPathAlgorithm
            dag() → ShortestPathAlgorithm
            dag(weight: CostDefinition<IncidenceGraph, AdditiveArithmetic & Comparable>) → ShortestPathAlgorithm
            dial(maximumEdgeWeight: Int) → ShortestPathAlgorithm
            dial(maximumEdgeWeight: Int, weight: CostDefinition<IncidenceGraph, Int>) → ShortestPathAlgorithm
            dijkstra() → ShortestPathAlgorithm
            dijkstra(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → ShortestPathAlgorithm
            idaStar(heuristic: Heuristic<EdgeValuedGraph & IncidenceGraph, AdditiveArithmetic & Comparable>) → ShortestPathAlgorithm
            idaStar(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>, heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic & Comparable>) → ShortestPathAlgorithm
            minimax() → ShortestPathAlgorithm
            minimax(weight: CostDefinition<IncidenceGraph, Comparable>) → ShortestPathAlgorithm
            spfa() → ShortestPathAlgorithm
            spfa(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → ShortestPathAlgorithm
            timeDependentDijkstra(departingAt: Comparable, arrival: (IncidenceGraph.EdgeDescriptor, Comparable) -> Comparable?) → ShortestPathAlgorithm
            uniformCostSearch() → ShortestPathAlgorithm
            uniformCostSearch(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → ShortestPathAlgorithm
            widest() → ShortestPathAlgorithm
            widest(weight: CostDefinition<IncidenceGraph, Comparable>) → ShortestPathAlgorithm
            zeroOneBFS() → ShortestPathAlgorithm
            zeroOneBFS(weight: CostDefinition<IncidenceGraph, Int>) → ShortestPathAlgorithm
            """
        }
    }

    @Test func shortestDistance() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestDistance(from: 0, to: 1, using: .1️⃣)")
        } matches: {
            """
            aStar(heuristic: Heuristic<EdgeValuedGraph & IncidenceGraph, AdditiveArithmetic & Comparable>) → ShortestDistanceAlgorithm
            aStar(heuristic: Heuristic<EdgeValuedGraph & IncidenceGraph, AdditiveArithmetic>, calculateTotalCost: (AdditiveArithmetic & Comparable, AdditiveArithmetic) -> Comparable) → ShortestDistanceAlgorithm
            aStar(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>, heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic & Comparable>) → ShortestDistanceAlgorithm
            aStar(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>, heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic>, calculateTotalCost: (AdditiveArithmetic & Comparable, AdditiveArithmetic) -> Comparable) → ShortestDistanceAlgorithm
            bellmanFord() → ShortestDistanceAlgorithm
            bellmanFord(weight: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → ShortestDistanceAlgorithm
            bfs() → ShortestDistanceAlgorithm
            dial(maximumEdgeWeight: Int) → ShortestDistanceAlgorithm
            dial(maximumEdgeWeight: Int, weight: CostDefinition<IncidenceGraph, Int>) → ShortestDistanceAlgorithm
            dijkstra() → ShortestDistanceAlgorithm
            dijkstra(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → ShortestDistanceAlgorithm
            spfa() → ShortestDistanceAlgorithm
            spfa(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → ShortestDistanceAlgorithm
            uniformCostSearch() → ShortestDistanceAlgorithm
            uniformCostSearch(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → ShortestDistanceAlgorithm
            zeroOneBFS() → ShortestDistanceAlgorithm
            zeroOneBFS(weight: CostDefinition<IncidenceGraph, Int>) → ShortestDistanceAlgorithm
            """
        }
    }

    @Test func shortestDistances() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestDistances(from: 0, using: .1️⃣)")
        } matches: {
            """
            bellmanFord() → ShortestDistancesAlgorithm
            bellmanFord(weight: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → ShortestDistancesAlgorithm
            bfs() → ShortestDistancesAlgorithm
            dag() → ShortestDistancesAlgorithm
            dag(weight: CostDefinition<TopologicallyOrderedGraph, AdditiveArithmetic & Comparable>) → ShortestDistancesAlgorithm
            dial(maximumEdgeWeight: Int) → ShortestDistancesAlgorithm
            dial(maximumEdgeWeight: Int, weight: CostDefinition<IncidenceGraph, Int>) → ShortestDistancesAlgorithm
            dijkstra() → ShortestDistancesAlgorithm
            dijkstra(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → ShortestDistancesAlgorithm
            spfa() → ShortestDistancesAlgorithm
            spfa(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → ShortestDistancesAlgorithm
            uniformCostSearch() → ShortestDistancesAlgorithm
            uniformCostSearch(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → ShortestDistancesAlgorithm
            zeroOneBFS() → ShortestDistancesAlgorithm
            zeroOneBFS(weight: CostDefinition<IncidenceGraph, Int>) → ShortestDistancesAlgorithm
            """
        }
    }

    @Test func shortestPaths() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestPaths(from: 0, using: .1️⃣)")
        } matches: {
            """
            backtrackingDijkstra() → SingleSourceAllShortestPathsAlgorithm
            backtrackingDijkstra(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → SingleSourceAllShortestPathsAlgorithm
            bellmanFord() → SingleSourceShortestPathAlgorithm
            bellmanFord(weight: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → SingleSourceShortestPathAlgorithm
            bfs() → BFSSearch<IncidenceGraph> // AllShortestPathsAlgorithm (Graphs)
            bfs() → SingleSourceShortestPathAlgorithm // SingleSourceShortestPathAlgorithm (Graphs)
            dial(maximumEdgeWeight: Int) → DialShortestDistances<EdgeValuedGraph & IncidenceGraph> // AllShortestPathsAlgorithm (Graphs)
            dial(maximumEdgeWeight: Int) → SingleSourceShortestPathAlgorithm // SingleSourceShortestPathAlgorithm (Graphs)
            dial(maximumEdgeWeight: Int, weight: CostDefinition<IncidenceGraph & VertexListGraph, Int>) → SingleSourceShortestPathAlgorithm // SingleSourceShortestPathAlgorithm (Graphs)
            dial(maximumEdgeWeight: Int, weight: CostDefinition<IncidenceGraph, Int>) → DialShortestDistances<IncidenceGraph> // AllShortestPathsAlgorithm (Graphs)
            dijkstra() → DijkstraSearch<EdgeValuedGraph & IncidenceGraph, Nonnegative<AdditiveArithmetic & Comparable>> // AllShortestPathsAlgorithm (Graphs)
            dijkstra() → SingleSourceShortestPathAlgorithm // SingleSourceShortestPathAlgorithm (Graphs)
            dijkstra(weight: CostDefinition<IncidenceGraph & VertexListGraph, NonnegativeWeight>) → SingleSourceShortestPathAlgorithm // SingleSourceShortestPathAlgorithm (Graphs)
            dijkstra(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → DijkstraSearch<IncidenceGraph, NonnegativeWeight> // AllShortestPathsAlgorithm (Graphs)
            spfa() → SingleSourceShortestPathAlgorithm
            spfa(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → SingleSourceShortestPathAlgorithm
            uniformCostSearch() → SingleSourceShortestPathAlgorithm // SingleSourceShortestPathAlgorithm (Graphs)
            uniformCostSearch() → UniformCostSearchAlgorithm<EdgeValuedGraph & IncidenceGraph, Nonnegative<AdditiveArithmetic & Comparable>> // AllShortestPathsAlgorithm (Graphs)
            uniformCostSearch(weight: CostDefinition<IncidenceGraph & VertexListGraph, NonnegativeWeight>) → SingleSourceShortestPathAlgorithm // SingleSourceShortestPathAlgorithm (Graphs)
            uniformCostSearch(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → UniformCostSearchAlgorithm<IncidenceGraph, NonnegativeWeight> // AllShortestPathsAlgorithm (Graphs)
            zeroOneBFS() → DialShortestDistances<EdgeValuedGraph & IncidenceGraph> // AllShortestPathsAlgorithm (Graphs)
            zeroOneBFS() → SingleSourceShortestPathAlgorithm // SingleSourceShortestPathAlgorithm (Graphs)
            zeroOneBFS(weight: CostDefinition<IncidenceGraph & VertexListGraph, Int>) → SingleSourceShortestPathAlgorithm // SingleSourceShortestPathAlgorithm (Graphs)
            zeroOneBFS(weight: CostDefinition<IncidenceGraph, Int>) → DialShortestDistances<IncidenceGraph> // AllShortestPathsAlgorithm (Graphs)
            """
        }
    }

    @Test func shortestPathsForAllPairs() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestPathsForAllPairs(using: .1️⃣)")
        } matches: {
            """
            bellmanFord() → BellmanFord<EdgeListGraph & EdgeValuedGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>
            bellmanFord(weight: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → BellmanFord<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>
            bfs() → BFSSearch<IncidenceGraph & VertexListGraph>
            dial(maximumEdgeWeight: Int) → DialShortestDistances<EdgeValuedGraph & IncidenceGraph & VertexListGraph>
            dial(maximumEdgeWeight: Int, weight: CostDefinition<IncidenceGraph & VertexListGraph, Int>) → DialShortestDistances<IncidenceGraph & VertexListGraph>
            dijkstra() → DijkstraSearch<EdgeValuedGraph & IncidenceGraph & VertexListGraph, Nonnegative<AdditiveArithmetic & Comparable>>
            dijkstra(weight: CostDefinition<IncidenceGraph & VertexListGraph, NonnegativeWeight>) → DijkstraSearch<IncidenceGraph & VertexListGraph, NonnegativeWeight>
            floydWarshall() → ShortestPathsForAllPairsAlgorithm
            floydWarshall(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → ShortestPathsForAllPairsAlgorithm
            johnson() → Johnson<EdgeValuedGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>
            johnson(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → Johnson<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>
            spfa() → SPFA<EdgeValuedGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>
            spfa(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → SPFA<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>
            uniformCostSearch() → UniformCostSearchAlgorithm<EdgeValuedGraph & IncidenceGraph & VertexListGraph, Nonnegative<AdditiveArithmetic & Comparable>>
            uniformCostSearch(weight: CostDefinition<IncidenceGraph & VertexListGraph, NonnegativeWeight>) → UniformCostSearchAlgorithm<IncidenceGraph & VertexListGraph, NonnegativeWeight>
            zeroOneBFS() → DialShortestDistances<EdgeValuedGraph & IncidenceGraph & VertexListGraph>
            zeroOneBFS(weight: CostDefinition<IncidenceGraph & VertexListGraph, Int>) → DialShortestDistances<IncidenceGraph & VertexListGraph>
            """
        }
    }

    @Test func allShortestPaths() {
        assertCompletions(matching: \.isStaticMethod) {
            client("allShortestPaths(from: 0, to: 1, using: .1️⃣)")
        } matches: {
            """
            backtrackingDijkstra() → AllShortestPathsAlgorithm
            backtrackingDijkstra(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → AllShortestPathsAlgorithm
            bfs() → BFSSearch<IncidenceGraph>
            dial(maximumEdgeWeight: Int) → DialShortestDistances<EdgeValuedGraph & IncidenceGraph>
            dial(maximumEdgeWeight: Int, weight: CostDefinition<IncidenceGraph, Int>) → DialShortestDistances<IncidenceGraph>
            dijkstra() → DijkstraSearch<EdgeValuedGraph & IncidenceGraph, Nonnegative<AdditiveArithmetic & Comparable>>
            dijkstra(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → DijkstraSearch<IncidenceGraph, NonnegativeWeight>
            uniformCostSearch() → UniformCostSearchAlgorithm<EdgeValuedGraph & IncidenceGraph, Nonnegative<AdditiveArithmetic & Comparable>>
            uniformCostSearch(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → UniformCostSearchAlgorithm<IncidenceGraph, NonnegativeWeight>
            zeroOneBFS() → DialShortestDistances<EdgeValuedGraph & IncidenceGraph>
            zeroOneBFS(weight: CostDefinition<IncidenceGraph, Int>) → DialShortestDistances<IncidenceGraph>
            """
        }
    }

    @Test func shortestPathCount() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestPathCount(from: 0, to: 1, using: .1️⃣)")
        } matches: {
            """
            bfs() → ShortestPathCountAlgorithm
            """
        }
    }

    @Test func longestPath() {
        assertCompletions(matching: \.isStaticMethod) {
            client("longestPath(from: 0, to: 1, using: .1️⃣)")
        } matches: {
            """
            dag() → LongestPathAlgorithm
            dag(weight: CostDefinition<IncidenceGraph, AdditiveArithmetic & Comparable>) → LongestPathAlgorithm
            """
        }
    }

    @Test func search() {
        assertCompletions(matching: \.isStaticMethod) {
            client("search(from: 0, using: .1️⃣)")
        } matches: {
            """
            aStar(heuristic: Heuristic<EdgeValuedGraph & IncidenceGraph, AdditiveArithmetic & Comparable>) → SearchAlgorithm
            aStar(heuristic: Heuristic<EdgeValuedGraph & IncidenceGraph, AdditiveArithmetic>, calculateTotalCost: (AdditiveArithmetic & Comparable, AdditiveArithmetic) -> Comparable) → SearchAlgorithm
            aStar(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>, heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic & Comparable>) → SearchAlgorithm
            aStar(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>, heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic>, calculateTotalCost: (AdditiveArithmetic & Comparable, AdditiveArithmetic) -> Comparable) → SearchAlgorithm
            bfs() → SearchAlgorithm
            dfs() → SearchAlgorithm
            dfs(order: DFSOrder<IncidenceGraph>) → SearchAlgorithm
            dial(maximumEdgeWeight: Int) → SearchAlgorithm
            dial(maximumEdgeWeight: Int, weight: CostDefinition<IncidenceGraph, Int>) → SearchAlgorithm
            dijkstra() → SearchAlgorithm
            dijkstra(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → SearchAlgorithm
            iterativelyDeepeningDFS() → SearchAlgorithm
            iterativelyDeepeningDFS(maxDepth: UInt?) → SearchAlgorithm
            uniformCostSearch() → SearchAlgorithm
            uniformCostSearch(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → SearchAlgorithm
            zeroOneBFS() → SearchAlgorithm
            zeroOneBFS(weight: CostDefinition<IncidenceGraph, Int>) → SearchAlgorithm
            """
        }
    }

    @Test func traverse() {
        assertCompletions(matching: \.isStaticMethod) {
            client("traverse(from: 0, using: .1️⃣)")
        } matches: {
            """
            aStar(heuristic: Heuristic<EdgeValuedGraph & IncidenceGraph, AdditiveArithmetic & Comparable>) → AStarSearch<EdgeValuedGraph & IncidenceGraph, Nonnegative<AdditiveArithmetic & Comparable>, AdditiveArithmetic & Comparable, AdditiveArithmetic & Comparable>
            aStar(heuristic: Heuristic<EdgeValuedGraph & IncidenceGraph, AdditiveArithmetic>, calculateTotalCost: (AdditiveArithmetic & Comparable, AdditiveArithmetic) -> Comparable) → AStarSearch<EdgeValuedGraph & IncidenceGraph, Nonnegative<AdditiveArithmetic & Comparable>, AdditiveArithmetic, Comparable>
            aStar(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>, heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic & Comparable>) → AStarSearch<IncidenceGraph, NonnegativeWeight, AdditiveArithmetic & Comparable, AdditiveArithmetic & Comparable>
            aStar(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>, heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic>, calculateTotalCost: (AdditiveArithmetic & Comparable, AdditiveArithmetic) -> Comparable) → AStarSearch<IncidenceGraph, NonnegativeWeight, AdditiveArithmetic, Comparable>
            bestFirst(heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic & Comparable>) → TraversalAlgorithm
            bfs() → TraversalAlgorithm
            dfs() → TraversalAlgorithm
            dfs(order: DFSOrder<IncidenceGraph>) → TraversalAlgorithm
            dijkstra() → DijkstraSearch<EdgeValuedGraph & IncidenceGraph, Nonnegative<AdditiveArithmetic & Comparable>>
            dijkstra(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → DijkstraSearch<IncidenceGraph, NonnegativeWeight>
            iterativelyDeepeningDFS() → TraversalAlgorithm
            iterativelyDeepeningDFS(maxDepth: UInt?) → TraversalAlgorithm
            uniformCostSearch() → UniformCostSearchAlgorithm<EdgeValuedGraph & IncidenceGraph, Nonnegative<AdditiveArithmetic & Comparable>>
            uniformCostSearch(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → UniformCostSearchAlgorithm<IncidenceGraph, NonnegativeWeight>
            """
        }
    }

    @Test func minimumSpanningTree() {
        assertCompletions(matching: \.isStaticMethod) {
            client("minimumSpanningTree(using: .1️⃣)")
        } matches: {
            """
            boruvka() → MinimumSpanningTreeAlgorithm
            boruvka(weight: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → MinimumSpanningTreeAlgorithm
            kruskal() → MinimumSpanningTreeAlgorithm
            kruskal(weight: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → MinimumSpanningTreeAlgorithm
            prim() → MinimumSpanningTreeAlgorithm
            prim(startVertex: Hashable) → MinimumSpanningTreeAlgorithm
            prim(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → MinimumSpanningTreeAlgorithm
            prim(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>, startVertex: Hashable) → MinimumSpanningTreeAlgorithm
            """
        }
    }

    @Test func minimumSpanningForest() {
        assertCompletions(matching: \.isStaticMethod) {
            client("minimumSpanningForest(using: .1️⃣)")
        } matches: {
            """
            boruvka() → MinimumSpanningForestAlgorithm
            boruvka(weight: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → MinimumSpanningForestAlgorithm
            kruskal() → MinimumSpanningForestAlgorithm
            kruskal(weight: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → MinimumSpanningForestAlgorithm
            prim() → MinimumSpanningForestAlgorithm
            prim(startVertex: Hashable) → MinimumSpanningForestAlgorithm
            prim(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → MinimumSpanningForestAlgorithm
            prim(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>, startVertex: Hashable) → MinimumSpanningForestAlgorithm
            """
        }
    }

    @Test func eulerianPath() {
        assertCompletions(matching: \.isStaticMethod) {
            client("eulerianPath(using: .1️⃣)")
        } matches: {
            """
            hierholzer() → EulerianPathAlgorithm
            """
        }
    }

    @Test func eulerianCycle() {
        assertCompletions(matching: \.isStaticMethod) {
            client("eulerianCycle(using: .1️⃣)")
        } matches: {
            """
            hierholzer() → EulerianCycleAlgorithm
            """
        }
    }

    @Test func hamiltonianPath() {
        assertCompletions(matching: \.isStaticMethod) {
            client("hamiltonianPath(using: .1️⃣)")
        } matches: {
            """
            backtracking() → HamiltonianPathAlgorithm
            heuristic() → HamiltonianPathAlgorithm
            heuristic(heuristic: HeuristicHamiltonian<IncidenceGraph & VertexListGraph>.Heuristic) → HamiltonianPathAlgorithm
            """
        }
    }

    @Test func hamiltonianCycle() {
        assertCompletions(matching: \.isStaticMethod) {
            client("hamiltonianCycle(using: .1️⃣)")
        } matches: {
            """
            backtracking() → HamiltonianCycleAlgorithm
            heuristic() → HamiltonianCycleAlgorithm
            heuristic(heuristic: HeuristicHamiltonian<IncidenceGraph & VertexListGraph>.Heuristic) → HamiltonianCycleAlgorithm
            """
        }
    }

    @Test func topologicalSort() {
        assertCompletions(matching: \.isStaticMethod) {
            client("topologicalSort(using: .1️⃣)")
        } matches: {
            """
            dfs() → TopologicalSortAlgorithm
            kahn() → TopologicalSortAlgorithm
            """
        }
    }

    @Test func centrality() {
        assertCompletions(matching: \.isStaticMethod) {
            client("centrality(using: .1️⃣)")
        } matches: {
            """
            betweenness() → CentralityAlgorithm
            betweenness(normalized: Bool) → CentralityAlgorithm
            betweenness(using: SingleSourceAllShortestPathsAlgorithm) → CentralityAlgorithm
            betweenness(using: SingleSourceAllShortestPathsAlgorithm, normalized: Bool, isDirected: Bool) → CentralityAlgorithm
            closeness() → CentralityAlgorithm
            closeness(using: ShortestDistancesAlgorithm) → CentralityAlgorithm
            degree() → CentralityAlgorithm
            degree(normalized: Bool) → CentralityAlgorithm
            eigenvector() → CentralityAlgorithm
            eigenvector(maxIterations: Int, tolerance: Double) → CentralityAlgorithm
            harmonic() → CentralityAlgorithm
            harmonic(using: ShortestDistancesAlgorithm) → CentralityAlgorithm
            pageRank() → CentralityAlgorithm // CentralityAlgorithm (Graphs)
            pageRank() → PageRankCentrality<IncidenceGraph & VertexListGraph> // PersonalizedPageRankAlgorithm (Graphs)
            pageRank(dampingFactor: Double, maxIterations: Int, tolerance: Double) → CentralityAlgorithm // CentralityAlgorithm (Graphs)
            pageRank(dampingFactor: Double, maxIterations: Int, tolerance: Double) → PageRankCentrality<IncidenceGraph & VertexListGraph> // PersonalizedPageRankAlgorithm (Graphs)
            pageRank(personalization: PropertyMap) → PersonalizedPageRankAlgorithm
            pageRank(personalization: PropertyMap, dampingFactor: Double, maxIterations: Int, tolerance: Double) → PersonalizedPageRankAlgorithm
            """
        }
    }

    @Test func connectedComponents() {
        assertCompletions(matching: \.isStaticMethod) {
            client("connectedComponents(using: .1️⃣)")
        } matches: {
            """
            dfs() → ConnectedComponentsAlgorithm
            unionFind() → ConnectedComponentsAlgorithm
            """
        }
    }

    @Test func shortestRoute() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestRoute(from: 0, visiting: [1], using: .1️⃣)")
        } matches: {
            """
            heldKarp() → StopRouteAlgorithm
            heldKarp(using: SearchAlgorithm) → StopRouteAlgorithm
            heldKarp(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → StopRouteAlgorithm
            twoOpt() → StopRouteAlgorithm
            twoOpt(using: SearchAlgorithm) → StopRouteAlgorithm
            twoOpt(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → StopRouteAlgorithm
            """
        }
    }

    @Test func minimumCut() {
        assertCompletions(matching: \.isStaticMethod) {
            client("minimumCut(using: .1️⃣)")
        } matches: {
            """
            stoerWagner() → MinimumCutAlgorithm
            stoerWagner(weight: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, Comparable & Numeric>) → MinimumCutAlgorithm
            """
        }
    }

    @Test func maximumFlow() {
        assertCompletions(matching: \.isStaticMethod) {
            client("maximumFlow(from: 0, to: 1, using: .1️⃣)")
        } matches: {
            """
            dinic() → MaxFlowAlgorithm
            dinic(capacity: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → MaxFlowAlgorithm
            edmondsKarp() → MaxFlowAlgorithm
            edmondsKarp(capacity: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → MaxFlowAlgorithm
            fordFulkerson() → MaxFlowAlgorithm
            fordFulkerson(capacity: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → MaxFlowAlgorithm
            """
        }
    }

    @Test func isTree() {
        assertCompletions(matching: \.isStaticMethod) {
            client("isTree(using: .1️⃣)")
        } matches: {
            """
            bfs() → TreePropertyAlgorithm
            composite(connectedAlgorithm: ConnectedPropertyAlgorithm, cyclicAlgorithm: CyclicPropertyAlgorithm) → TreePropertyAlgorithm
            dfs() → TreePropertyAlgorithm
            singlePass() → TreePropertyAlgorithm
            """
        }
    }

    @Test func isBipartite() {
        assertCompletions(matching: \.isStaticMethod) {
            client("isBipartite(using: .1️⃣)")
        } matches: {
            """
            bfs() → BipartitePropertyAlgorithm
            dfs() → BipartitePropertyAlgorithm
            """
        }
    }
}
