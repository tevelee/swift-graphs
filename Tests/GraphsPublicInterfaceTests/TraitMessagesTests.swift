import Graphs

// These functions never run. They are compiled with every combination of traits, against the real declarations when a trait is
// enabled and against the ones in DisabledTraits otherwise. A signature that differs fails to compile in one of them, so a
// disabled trait is always reported by name. Unavailable functions may use unavailable declarations.

private typealias Network = AdjacencyList
private typealias Vertex = Network.VertexDescriptor

private enum Distance: EdgeProperty { static let defaultValue = 1.0 }
private enum Position: VertexProperty { static let defaultValue = SIMD2<Double>.zero }

extension EdgePropertyValues {
    fileprivate var distance: Double {
        get { self[Distance.self] }
        set { self[Distance.self] = newValue }
    }
}

extension VertexPropertyValues {
    fileprivate var position: SIMD2<Double> {
        get { self[Position.self] }
        set { self[Position.self] = newValue }
    }
}

@available(*, unavailable)
private func weightedTraversals(graph: WeightedGraph<Int, UInt>) {
    let estimate = Heuristic<WeightedGraph<Int, UInt>, UInt>.uniform(0)
    _ = graph.traverse(from: 0, using: .aStar(weight: .value, heuristic: estimate).excluding([1]).traversal(edges: .examined))
    _ = graph.traverse(from: 0, using: .aStar(heuristic: estimate).traversal(edges: .relaxed))
    _ = graph.traverse(from: 0, using: .aStar(weight: .value, heuristic: estimate, calculateTotalCost: +).traversal())
    _ = graph.traverse(from: 0, using: .aStar(heuristic: estimate, calculateTotalCost: +).traversal())
    _ = graph.traverse(from: 0, using: .dijkstra(weight: .value).observing(.vertexExamined) { _ in }.traversal(edges: .relaxed))
    _ = graph.traverse(from: 0, using: .dijkstra().traversal(edges: .relaxed).observing(.edgeRelaxed) { _ in })
    _ = graph.traverse(from: 0, using: .uniformCostSearch(weight: .value).traversal().observing(.edgeExamined) { _ in })
    _ = graph.traverse(from: 0, using: .dijkstra().traversal().observing(.edgeNotRelaxed) { _ in })
    _ = graph.traverse(from: 0, using: .uniformCostSearch().withinCost(2).stoppingAfterExpanding(2).traversal(edges: .relaxed))
}

@available(*, unavailable)
private func pathfinding(graph: Network, from a: Vertex, to b: Vertex) {
    _ = graph.traverse(from: a, using: .bestFirst(heuristic: .uniform(0)))
    let strategy = BestFirstTraversal<Network, Int>(heuristic: .uniform(0))
    _ = graph.traverse(
        from: a,
        using:
            strategy
            .observing(.vertexExamined) { (_: Vertex) in }
            .observing(.edgeExamined) { (_: Network.EdgeDescriptor) in }
            .observing(.edgeRelaxed) { (_: EdgeRelaxation<Network.EdgeDescriptor, UInt>) in }
    )
    _ = graph.traverse(
        from: a,
        using: .bestFirst(heuristic: strategy.heuristic).observing { event in
            if case .vertexExamined(let vertex) = event { _ = vertex }
        }
    )
    _ = graph.fromAnyOf([a, b]).search(using: .uniformCostSearch(weight: .unit))
    _ = graph.fromAnyOf([a, b]).search(using: .dijkstra(weight: .unit))
    _ = graph.fromAnyOf([a, b]).search(using: .dial(maximumEdgeWeight: 1, weight: .uniform(1)))
    _ = graph.fromAnyOf([a, b]).search(using: .zeroOneBFS(weight: .uniform(1)))
    _ = graph.searchTree(from: a, using: .dijkstra(weight: .unit))
    _ = graph.searchTree(from: a, using: .uniformCostSearch(weight: .unit))
    _ = graph.searchTree(from: a, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1)))
    _ = graph.searchTree(from: a, using: .zeroOneBFS(weight: .uniform(1)))
    _ = graph.allPaths(from: a, to: b, using: .dfs()).map(\.vertices)
    _ = graph.allPaths(from: a, to: b, using: .dfs(maxLength: 3).allowingTraversal { $0.depth < 3 })
    let simplePaths = DepthFirstAllPaths<Network>().allowingTraversal { step in
        step.from != step.to && step.previousEdge != step.edge
    }
    _ = graph.allPaths(from: a, to: b, using: simplePaths)
    _ = graph.allShortestPaths(from: a, until: { $0 == b }, weight: .unit)
    _ = graph.allPaths(from: a, to: b, using: .yen(weight: .unit))
    _ = graph.shortestPathSequence(from: a, to: b, weight: .unit)
    _ = graph.shortestPathSequence(from: a, to: b, using: .dijkstra(weight: .unit).recordingAllPredecessors())
    _ = graph.shortestPath(from: a, to: b, using: .dijkstra(weight: .unit).withinCost(2))
    _ = graph.shortestDistance(from: a, to: b, using: .aStar(weight: .unit, heuristic: .uniform(0)).withinCost(2))
    _ = graph.shortestPath(from: a, to: b, weight: .nonnegative(.property(\.distance)))
    let _: Double? = graph.shortestDistance(from: a, to: b, weight: .nonnegative(.property(\.distance)))
    _ = graph.shortestPath(from: a, until: { $0 == b }, weight: .nonnegative(.property(\.distance)))
    _ = graph.fromAnyOf([a, b]).shortestPath(to: b, weight: .nonnegative(.property(\.distance)))
    _ = graph.shortestRoute(from: a, to: b, visiting: [a, b])
    _ = graph.shortestRoute(from: a, to: b, visiting: [a, b], weight: .nonnegative(.property(\.distance)))
    _ = graph.shortestRoute(from: a, visiting: [b], using: .heldKarp(using: .bfs()))
    _ = graph.shortestRoute(from: a, visiting: [b], using: .heldKarp(weight: .nonnegative(.property(\.distance))))
    _ = graph.shortestRoute(from: a, visiting: [b], using: .twoOpt(using: .bfs()))
    _ = graph.shortestRoute(from: a, visiting: [b], using: .twoOpt(weight: .nonnegative(.property(\.distance))))
    _ = graph.shortestPaths(from: a, weight: .nonnegative(.property(\.distance)))
    _ = graph.shortestPath(from: a, to: b, using: .dijkstra(weight: .nonnegative(.property(\.distance))))
    _ = graph.shortestPath(from: a, to: b, using: .aStar(weight: .nonnegative(.property(\.distance)), heuristic: .uniform(0)))
    let straight = Heuristic<Network, Double>.euclideanDistance(to: b, of: \.position)
    _ = graph.shortestPath(from: a, to: b, using: .aStar(weight: .nonnegative(.property(\.distance)), heuristic: straight))
    let blocks = Heuristic<Network, Double>.manhattanDistance(to: b, of: \.position)
    _ = graph.shortestPath(from: a, to: b, using: .aStar(weight: .nonnegative(.property(\.distance)), heuristic: blocks))
    _ = graph.shortestPath(from: a, to: b, using: .bellmanFord(weight: .property(\.distance)))
    _ = graph.shortestPath(from: a, to: b, using: .bidirectionalDijkstra(weight: .nonnegative(.property(\.distance))))
    _ = graph.shortestPaths(from: a, using: .bellmanFord(weight: .property(\.distance)))
    let _: Double? = graph.shortestDistance(from: a, to: b, using: .dijkstra(weight: .nonnegative(.property(\.distance))))
    _ = graph.shortestDistance(from: a, until: { $0 == b }, using: .aStar(weight: .unit, heuristic: .uniform(0)))
    _ = graph.shortestDistance(from: a, to: b, using: .aStar(weight: .unit, heuristic: .uniform(0), calculateTotalCost: +))
    _ = graph.shortestDistances(from: a, using: .dijkstra(weight: .unit))
    _ = graph.shortestDistance(from: a, to: b, using: .bellmanFord(weight: .uniform(-1)))
    _ = graph.shortestDistance(from: a, to: b, using: .spfa(weight: .uniform(-1)))
    _ = graph.shortestPath(from: a, to: b, using: .uniformCostSearch(weight: .unit))
    _ = graph.search(from: a, using: .dial(maximumEdgeWeight: 3, weight: .uniform(1)))
    _ = graph.shortestPath(from: a, to: b, using: .zeroOneBFS(weight: .uniform(1)))
    _ = graph.shortestPaths(from: a, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1)))
    _ = graph.shortestDistances(from: a, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1)))
    _ = graph.shortestPaths(from: a, using: .dijkstra(weight: .unit))
    _ = graph.shortestPaths(from: a, using: .spfa(weight: .property(\.distance)))
    _ = graph.kShortestPaths(from: a, to: b, k: 3, weight: .nonnegative(.property(\.distance)))
    _ = graph.kShortestPaths(from: a, to: b, k: 3, using: .yen(weight: .nonnegative(.property(\.distance))))
    _ = graph.shortestDistances(from: a, using: .bellmanFord(weight: .uniform(-1)))
    _ = graph.shortestDistances(from: a, using: .spfa(weight: .uniform(-1)))
    _ = graph.shortestDistances(from: a, using: .uniformCostSearch(weight: .unit))
    _ = graph.shortestPaths(from: a, using: .uniformCostSearch(weight: .unit))
    _ = graph.shortestPaths(from: a, using: .dijkstra(weight: .unit).recordingAllPredecessors()).predecessors
    _ = graph.shortestPaths(from: a, using: .uniformCostSearch(weight: .unit).recordingAllPredecessors()).predecessors
    _ = graph.shortestPaths(from: a, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1)).recordingAllPredecessors()).predecessors
    _ = graph.shortestPaths(from: a, using: .zeroOneBFS(weight: .uniform(1)).recordingAllPredecessors()).predecessors
    _ = graph.allPairs.shortestPaths(using: .bellmanFord(weight: .uniform(-1)).allPairs())
    _ = graph.allPairs.shortestPaths(using: .spfa(weight: .uniform(-1)).allPairs())
    _ = graph.allPairs.shortestPaths(using: .uniformCostSearch(weight: .unit).allPairs())
    _ = graph.allPairs.shortestPaths(using: .dijkstra(weight: .unit).allPairs())
    _ = graph.allPairs.shortestPaths(using: .zeroOneBFS(weight: .uniform(1)).allPairs())
    _ = graph.allShortestPaths(from: a, to: b, using: .zeroOneBFS(weight: .uniform(1)).recordingAllPredecessors())
    _ = graph.allShortestPaths(from: a, to: b, using: .uniformCostSearch(weight: .unit).recordingAllPredecessors())
    let departures = InlineGraph(edges: [(0, 1), (1, 2)])
    let saved = departures.contractionHierarchy(weight: .unit).snapshot()
    _ = ContractionHierarchy.restore(from: saved, graph: departures, weight: .unit).shortestDistance(from: 0, to: 2)
    _ = departures.shortestPath(from: 0, to: 2, using: ContractionHierarchyShortestPath(weight: .unit))
    _ = graph.contractionHierarchy(weight: .unit).shortestPath(from: a, to: b)
    let hierarchy = graph.contractionHierarchy(weight: .uniform(UInt(1)), vertexRank: { _ in 0 })
    let _: UInt? = hierarchy.shortestDistance(from: a, to: b)
    _ = ContractionHierarchy.prepare(graph: graph, weight: .unit)
    _ = graph.allPairs.shortestPaths(weight: .property(\.distance))
    _ = graph.allPairs.shortestPaths(using: .floydWarshall(weight: .property(\.distance)))
    _ = graph.allPairs.shortestPaths(using: .johnson(weight: .property(\.distance)))
    _ = graph.allShortestPaths(from: a, to: b, weight: .nonnegative(.property(\.distance)))
    _ = graph.allPaths(from: a, to: b, maxLength: 3)
    _ = graph.search(from: a, using: .dijkstra(weight: .nonnegative(.property(\.distance))))
    _ = graph.search(from: a, using: .aStar(weight: .nonnegative(.property(\.distance)), heuristic: .uniform(0)))
    _ = graph.search(from: a, using: .uniformCostSearch(weight: .nonnegative(.property(\.distance))))
}

@available(*, unavailable)
private func labelComponents<G: BidirectionalGraph & VertexListGraph>(
    graph: G,
    labels: inout some MutablePropertyMap<G.VertexDescriptor, Int?>
) {
    _ = graph.components.weak(storingLabelsIn: &labels)
}

@available(*, unavailable)
private func connectivity(graph: Network, from a: Vertex, to b: Vertex) {
    let record = { (_: [Vertex]) in }
    _ = graph.components.weak(using: .dfs().observing(.vertexDiscovered) { _ in }.observing(.componentFinished, record))
    _ = graph.components.weak(using: .unionFind().observing(.componentFinished, record))
    _ = graph.components.strong(using: .tarjan().observing(.componentFinished, record))
    _ = graph.components.strong(using: .kosaraju().observing(.edgeExamined) { _ in }.observing(.componentFinished, record))
    _ = graph.components.strongSequence().observing(.componentFinished, record)
    _ = graph.components.weakSequence().observing(.componentFinished, record)
    _ = graph.components.strongSequence()
    _ = graph.components.weakSequence()
    var labels = DictionaryPropertyMap<Vertex, Int?>(defaultValue: nil)
    _ = graph.components.weak(storingLabelsIn: &labels)
    var indices = IndexedPropertyMap(count: 2, repeating: Int?.none)
    _ = InlineGraph(edges: [(0, 1)]).components.weak(storingLabelsIn: &indices)
    _ = graph.readyGenerations()
    _ = graph.shortestPath(from: a, to: b, using: .dag(weight: .uniform(-1)))
    _ = graph.longestPath(from: a, to: b, using: .dag(weight: .uniform(1)))
    _ = graph.components.weak()
    _ = graph.components.weak(using: .dfs())
    _ = graph.components.weak(using: .unionFind())
    _ = graph.components.strong()
    _ = graph.components.strong(using: .kosaraju())
    _ = graph.components.strong(using: .tarjan())
    _ = graph.dominatorTree(from: a)
    _ = graph.dominatorForest(from: [a, b])
    _ = graph.dominatorForest(from: [a, b], using: .iterative())
    _ = graph.dominatorTree(from: a, using: .iterative())
    _ = graph.articulationPoints()
    _ = graph.articulationPoints(using: .tarjan())
    _ = graph.acyclicView()
    if let dag = graph.acyclicView() {
        _ = dag.pathCounts(from: a)
        _ = dag.checkedShortestDistances(from: a, weight: .uniform(-1))
        _ = dag.checkedLongestDistances(from: a, weight: .uniform(1))
        _ = dag.shortestDistances(from: a, using: .dag(weight: .uniform(-1)))
        _ = dag.longestPathSubgraph(from: a, to: b, weight: .uniform(1))
    }
    let order = graph.topologicalSort()
    let _: [[Vertex]]? = order.generations(in: graph)
    let _: TopologicalGenerationsResult<Vertex> = order.generationsResult(in: graph)
    let _: GraphPath<Vertex, Network.EdgeDescriptor>? = order.longestPath(in: graph, weight: .property(\.distance))
    let _: FilteredGraphView<Network>? = order.transitiveReduction(in: graph)
    _ = graph.topologicalSort(using: .dfs())
    _ = graph.topologicalSort(using: .kahn())
    _ = graph.topologicalGenerations()
    _ = graph.topologicalGenerations(using: .dfs())
    _ = graph.transitiveReduction(using: .kahn())
    _ = graph.findCycle()
    _ = graph.edgesBreakingCycles()
    _ = graph.edgesBreakingCycles(weight: .nonnegative(.property(\.distance)))
    _ = graph.components.condensation()
    _ = graph.components.condensation(using: .tarjan())
    _ = graph.transitiveReduction()
    _ = graph.pathCount(from: a, to: b)
    _ = graph.longestPath(weight: .property(\.distance))
    _ = graph.longestPath(from: a, to: b, weight: .property(\.distance))
}

@available(*, unavailable)
private func optimization(graph: Network, pairs: BipartiteGraphView<Network>, from a: Vertex, to b: Vertex) {
    _ = graph.spanningTreeEdges(using: .prim(weight: .uniform(1)))
    _ = graph.spanningTreeEdges(using: .kruskal(weight: .uniform(1)))
    _ = graph.maximumMatching()
    _ = graph.maximumMatching(using: .blossom())
    _ = pairs.maximumMatching()
    _ = pairs.maximumMatching(using: .hopcroftKarp())
    _ = pairs.maximumMatching(using: .hungarian(minimizing: .uniform(1)))
    _ = pairs.maximumMatching(using: .hungarian(maximizing: .uniform(UInt(1))))
    _ = pairs.maximumMatching(using: .hungarian(minimizing: .uniform(1)).observing(.vertexExamined) { (_: Vertex) in })
    _ = pairs.maximumMatching(using: .hungarian(maximizing: .uniform(1)).observing(.edgeExamined) { _ in })
    _ = graph.maximumMatching(using: .blossom().observing(.cases().matchingAugmented) { (_: Int) in })
    _ = pairs.maximumMatching(
        using: .hopcroftKarp().observing(.cases().matchingUpdated) { update in
            let _: Vertex = update.source
            let _: Vertex = update.destination
        }
    )
    _ = pairs.maximumMatching(
        using: .hungarian(minimizing: .uniform(1)).observing(.cases().alternatingPathFound) { (_: [Network.EdgeDescriptor]) in }
    )
    var partners = DictionaryPropertyMap<Vertex, Vertex?>(defaultValue: nil)
    _ = HopcroftKarp<BipartiteGraphView<Network>>().maximumMatching(in: pairs, storingPartnersIn: &partners)
    _ = pairs.maximumMatching(using: Hungarian(cost: .uniform(1)))
    var flows = DictionaryPropertyMap<Network.EdgeDescriptor, Int>(defaultValue: 0)
    let _: Int = graph.flow(from: a, to: b).maximum(capacity: .uniform(1), storingEdgeFlowsIn: &flows)
    _ = graph.flow(from: a, to: b).maximum(capacity: .property(\.distance))
    _ = graph.flow(from: a, to: b).maximum(using: .dinic(capacity: .property(\.distance)))
    _ = graph.flow(from: a, to: b).maximum(using: .edmondsKarp(capacity: .property(\.distance)))
    _ = graph.flow(from: a, to: b).maximum(using: .fordFulkerson(capacity: .property(\.distance)))
    _ = graph.flow(from: a, to: b).maximum(
        storingEdgeFlowsIn: &flows,
        using: .dinic(capacity: .uniform(1)).observing(.cases().levelAssigned) { _ = $0.vertex }
    )
    _ = graph.flow(from: a, to: b).maximum(
        using: .edmondsKarp(capacity: .uniform(1)).observing(.cases().pathSearchStarted) { _ = $0.sink }
    )
    _ = graph.flow(from: a, to: b).maximum(
        using: .fordFulkerson(capacity: .uniform(1)).augmentingPaths(using: .bfs()).observing(.cases().flowUpdated) { _ = $0.edge }
    )
    _ = graph.flow(from: a, to: b).minimumCost(capacity: .uniform(1), unitCost: .property(\.distance))
    _ = graph.flow(from: a, to: b).minimumCost(using: .successiveShortestPaths(capacity: .uniform(1), unitCost: .property(\.distance)))
    _ = graph.flow(from: a, to: b).minimumCost(
        using: .successiveShortestPaths(capacity: .uniform(1), unitCost: .property(\.distance))
            .observing(.cases().pathSearchStarted) { _ = $0.sink }
            .observing(.cases().pathAugmentationStarted) { (_: SuccessiveShortestPaths<Network, Double>.PathAugmentation) in }
            .observing(.cases().flowUpdated) { _ = $0.edge }
            .observing(.cases().iterationCompleted) { _ = $0.totalFlow }
    )
    _ = graph.minimumCut(weight: .property(\.distance))
    _ = graph.minimumCut(using: .stoerWagner(weight: .property(\.distance)))
    _ = graph.minimumSpanningForest(weight: .property(\.distance))
    _ = graph.minimumSpanningForest(using: .prim(weight: .property(\.distance)))
    _ = graph.minimumSpanningTree(weight: .property(\.distance))
    _ = graph.minimumSpanningTree(using: .boruvka(weight: .property(\.distance)))
    _ = graph.minimumSpanningTree(using: .kruskal(weight: .property(\.distance)))
    _ = graph.minimumSpanningTree(using: .prim(weight: .property(\.distance)))
    _ = graph.minimumSpanningTree(using: .prim(weight: .uniform(1)).startingAt(a))
    _ = graph.spanningTreeEdges(using: .prim(weight: .uniform(1)).startingAt(a))
}

@available(*, unavailable)
private func outgoingAnalysis<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
    _ = graph.vertexOrder()
    _ = graph.communities()
    _ = graph.communities(using: .louvain().weighted(by: .uniform(1)).withResolution(0.5).ordered(using: .largestDegreeFirst()))
    _ = graph.coloring(using: .greedy().ordered(using: .smallestLastVertex()))
    _ = graph.coloring(using: .greedy().ordered { _, _ in false })
    _ = graph.coloring(using: .dsatur().breakingTies { _, _ in false })
    let _: GraphColoring<G.VertexDescriptor, NamedColor> = graph.coloring(
        using: GreedyColoring().observing(.colorAssigned) { pair in
            let _: G.VertexDescriptor = pair.vertex
            let _: NamedColor = pair.color
        }
    )
    _ = graph.coloring(using: .dsatur().observing(.vertexExamined) { _ in })
    _ = graph.coloring(using: .welshPowell().observing(.cases().vertexSkipped) { _ in })
    _ = graph.coloring(using: .sequential(orderUsing: .smallestLastVertex()).observing(.cases().orderingSelected) {})
}

@available(*, unavailable)
private func colorMap<G: BidirectionalGraph & VertexListGraph>(
    graph: G,
    colors: inout some MutablePropertyMap<G.VertexDescriptor, Int?>
) {
    _ = graph.coloring(storingIn: &colors)
}

@available(*, unavailable)
private func analysis(graph: Network) throws {
    _ = graph.centrality()
    _ = graph.centrality(using: .betweenness())
    _ = graph.centrality(using: .betweenness().unnormalized())
    _ = graph.centrality(using: .betweenness(using: .bfs().recordingAllPredecessors(), normalized: false, isDirected: false).unnormalized())
    _ = graph.centrality(using: .closeness())
    _ = graph.centrality(using: .closeness(using: .bfs()))
    _ = graph.centrality(using: .harmonic())
    _ = graph.centrality(using: .harmonic(using: .bfs()))
    _ = graph.distanceMetrics.eccentricities(using: .bfs())
    _ = graph.distanceMetrics.radius(using: .bfs())
    _ = graph.distanceMetrics.diameter(using: .bfs())
    _ = graph.distanceMetrics.eccentricity(of: graph.vertices()[0], weight: .nonnegative(.property(\.distance)))
    _ = graph.distanceMetrics.eccentricities(weight: .nonnegative(.property(\.distance)))
    _ = graph.distanceMetrics.radius(weight: .nonnegative(.property(\.distance)))
    _ = graph.distanceMetrics.diameter(weight: .nonnegative(.property(\.distance)))
    _ = graph.centrality(using: .degree())
    _ = graph.centrality(using: .eigenvector())
    _ = graph.centrality(using: .pageRank())
    _ = graph.centrality(using: .degree().unnormalized())
    _ = graph.centrality(using: .eigenvector().weighted(by: .edge { _ in 2 }).converging(to: 0))
    let weights = DictionaryPropertyMap<Vertex, Double>(defaultValue: 1)
    var scores = DictionaryPropertyMap<Vertex, Double>(defaultValue: 0)
    let _: PageRankConvergence = graph.centrality(storingIn: &scores, using: .pageRank().converging(to: 0))
    _ = graph.centrality(using: .pageRank().weighted(by: .edge { _ in 2 }).converging(to: 0))
    _ = try graph.centrality(using: .pageRank(personalization: weights))
    _ = try graph.centrality(using: .pageRank().weighted(by: .edge { _ in 2 }).converging(to: 0).personalized(by: weights))
    let _: PageRankConvergence = try graph.centrality(storingIn: &scores, using: .pageRank().personalized(by: weights).weighted(by: .uniform(1)))
    _ = graph.centrality(storingIn: &scores, using: .pageRank().observing { _ in })
    let profile = PersonalizedPageRank<Network, DictionaryPropertyMap<Vertex, Double>>.pageRank(personalization: weights)
    _ = try graph.centrality(using: profile.observing { _ in })
    _ = try graph.centrality(storingIn: &scores, using: .pageRank(personalization: weights).observing { _ in })
    _ = graph.coloring()
    var colors = IndexedPropertyMap(count: 2, repeating: NamedColor?.none)
    _ = InlineGraph(edges: [(0, 1)]).coloring(storingIn: &colors)
    _ = graph.coloring(using: .dsatur())
    _ = graph.coloring(using: .greedy())
    _ = graph.coloring(using: .sequential(orderUsing: .smallestLastVertex()))
    _ = graph.coloring(using: .welshPowell())
    _ = graph.communities(using: .louvain())
    _ = graph.vertexOrder(using: .sorted { _, _ in false })
    _ = graph.vertexOrder(using: .smallestLastVertex())
    _ = graph.vertexOrder(using: .reverseCuthillMcKee())
}

@available(*, unavailable)
private func cliques(graph: Network, from a: Vertex) {
    _ = graph.maximalCliques()
    _ = graph.cliques()
    _ = graph.cliques(using: .bronKerbosch())
    _ = graph.maximalCliques(using: .bronKerbosch().containing(a).minimumSize(4).requiringReciprocalEdges())
    _ = graph.cliques(using: .bronKerbosch().minimumSize(2).observing { if case .cliqueFound = $0 {} })
    _ = BronKerbosch<Network>().containing(a).maximalCliques(in: graph)
}

@available(*, unavailable)
private func tours(graph: Network, from a: Vertex) {
    _ = graph.eulerian.path()
    _ = graph.eulerian.path(using: .hierholzer())
    _ = graph.eulerian.cycle()
    _ = graph.eulerian.cycle(using: .hierholzer())
    _ = graph.eulerian.cycle(using: .hierholzer().observing(.edgeExamined) { _ in })
    _ = graph.hamiltonian.path()
    _ = graph.hamiltonian.path(from: a)
    _ = graph.hamiltonian.path(from: a, to: a)
    _ = graph.hamiltonian.path(using: .backtracking())
    _ = graph.hamiltonian.path(using: .backtracking().observing(.vertexExamined) { _ in })
    _ = graph.hamiltonian.path(using: .backtracking().orderingCandidates(by: .degreeBased).observing(.edgeExamined) { _ in })
    _ = graph.hamiltonian.path(using: .heuristic())
    _ = graph.hamiltonian.cycle()
    _ = graph.hamiltonian.cycle(using: .backtracking())
    _ = graph.hamiltonian.cycle(using: .heuristic())
    _ = graph.hamiltonian.hasPath()
    _ = graph.hamiltonian.hasPath(using: .backtracking(), diracAlgorithm: .standard(), oreAlgorithm: .standard())
    _ = graph.hamiltonian.hasCycle()
    _ = graph.hamiltonian.hasCycle(using: .backtracking())
    _ = graph.hamiltonian.satisfiesDirac()
    _ = graph.hamiltonian.satisfiesDirac(using: .standard())
    _ = graph.hamiltonian.satisfiesOre()
    _ = graph.hamiltonian.satisfiesOre(using: .standard())
}

@available(*, unavailable)
private func isomorphism(graph: Network) {
    _ = graph.isIsomorphic(to: graph)
    _ = graph.isIsomorphic(to: graph, using: .vf2())
    _ = graph.isIsomorphic(to: graph, using: .vf2().matchingVertices(==).matchingEdges(==).observing(.vertexExamined) { _ in })
    _ = graph.isIsomorphic(to: graph, using: .weisfeilerLehman())
    _ = graph.findIsomorphism(to: graph, using: .weisfeilerLehman().matchingEdges(==).observing(.edgeExamined) { _ in })
    _ = graph.findIsomorphism(to: graph, using: .weisfeilerLehman().includingIncomingEdges().matchingVertices(==).observing(.vertexExamined) { _ in })
    _ = graph.isIsomorphic(to: graph, using: .enhancedWeisfeilerLehman())
    _ = graph.findIsomorphism(to: graph)
}

@available(*, unavailable)
private func derivedGraphs(graph: Network, matrix: AdjacencyMatrix, from a: Vertex) {
    _ = graph.products(with: graph).cartesian().outgoingEdges(of: Pair(a, a))
    _ = graph.products(with: graph).tensor().vertices()
    _ = graph.products(with: graph).strong().edges()
    _ = graph.products(with: graph).lexicographic().incomingEdges(of: Pair(a, a))
    _ = graph.products(with: graph).cartesian().search(from: Pair(a, a), using: .bfs())
    _ = CartesianProductGraph(left: graph, right: graph)
    _ = TensorProductGraph(left: graph, right: graph)
    _ = StrongProductGraph(left: graph, right: graph)
    _ = LexicographicProductGraph(left: graph, right: graph)
    _ = matrix.complement().edges()
    _ = matrix.complement().complement()
    _ = ComplementGraphView(base: matrix)
    let view = graph.expanded(initialState: 0) { steps, _ in steps + 1 }
    let start = view.start(at: a)
    _ = view.outgoingEdges(of: start).map(\.destination.state)
    _ = view.traverse(from: start, using: .bfs()).edges.map(\.edge)
    _ = view.shortestPath(from: start, until: { $0 == .init(vertex: a, state: 1) }, using: .bfs())
    let _: CostDefinition<StateExpandedGraphView<Network, Int>, Double> = view.costFromBase(.uniform(1))
    _ = (view.base, view.initialState)
}

@available(*, unavailable)
private func planarity(graph: Network, rotation: PlanarEmbedding<Vertex>) {
    _ = graph.isPlanar()
    _ = graph.isPlanar(using: .leftRight())
    _ = graph.isPlanar(using: .eulerFormula())
    _ = graph.satisfiesPlanarEdgeBound()
    _ = graph.satisfiesPlanarEdgeBound(assumingSimpleGraph: true)
    _ = graph.planarEmbedding()
    _ = graph.planarEmbedding(using: .leftRight())
    _ = graph.planarDrawing()
    _ = graph.planarDrawing(using: .straightLine())
    _ = graph.planarDrawing(using: .chrobakPayne())
    _ = graph.planarDrawing(using: .chrobakPayne().embedding(using: .leftRight()))
    _ = rotation.straightLineDrawing()
}

@available(*, unavailable)
private func generation() {
    _ = Network.randomGraph(vertexCount: 10)
    _ = Network.randomScaleFreeGraph(vertexCount: 10)
    _ = Network.randomSmallWorldGraph(vertexCount: 10)
    _ = Network.randomGraph(vertexCount: 10, using: .erdosRenyi(edgeProbability: 0.5))
    _ = Network.randomGraph(vertexCount: 10, using: .barabasiAlbert(edgesPerVertex: 2))
    _ = Network.randomGraph(vertexCount: 10, using: .wattsStrogatz(averageDegree: 4, rewiringProbability: 0.1))
    func send<T: Sendable>(_ type: T.Type) {}
    send(ErdosRenyi<Network>.Event.self)
    send(BarabasiAlbert<Network>.Event.self)
    send(WattsStrogatz<Network>.Event.self)
    send(WattsStrogatz<Network>.self)
    _ = ErdosRenyi<Network>(edgeProbability: 0.5).observing(.cases().edgeSkipped) { _ = $0.reason }
    _ = WattsStrogatz<Network>(averageDegree: 2, rewiringProbability: 0.5).observing(.cases().edgeRewired) { _ = $0.newDestination }
    _ = Network.randomGraph(
        vertexCount: 10,
        using: .independentEdges { _, _ in 0.5 }
            .withGenerator(SystemRandomNumberGenerator())
            .observing(.cases().vertexPairExamined) { _ in }
    )
}

@available(*, unavailable)
private func serialization(graph: Network) throws {
    var copy = graph
    let formatter = GraphFormatter()
    _ = try formatter.string(from: graph, using: .dot())
    _ = try formatter.string(from: graph, using: .graphML())
    _ = try formatter.string(from: graph, using: .json(prettyPrint: true))
    _ = try formatter.format(graph, using: .json(), vertexProperties: [], edgeProperties: [])
    try formatter.read("{}", using: .json(), into: &copy)
}

@available(*, unavailable)
private func gridHeuristics(to goal: GridGraph.Vertex) {
    _ = Heuristic<GridGraph, UInt>.manhattanDistance(to: goal)
    _ = Heuristic<GridGraph, Double>.euclideanDistance(to: goal)
}

@available(*, unavailable)
private func graphTypes() {
    _ = GridGraph(width: 3, height: 3)
    _ = GridGraph.cells(in: ["..#"]) { $0 != "#" }
    _ = GridGraph(width: 3, height: 3, allowedDirections: .all)
    _ = BipartiteAdjacencyList()
    _ = CSREdgeStorage<Int>().indexed()
    _ = COOEdgeStorage<Int>().indexed()
    let _: AdjacencyList.CSR.Indexed = AdjacencyList.with(vertices: .ordered(), edges: .csr().indexed())
    let _: AdjacencyList.COO.Indexed = AdjacencyList.with(edges: .coo().indexed())
    _ = AdjacencyList.Binary.Indexed(edgeStorage: .binary().indexed())
    var tree = AdjacencyListWithEdges(edgeStorage: BinaryEdgeStore())
    let root = tree.addVertex()
    let child = tree.addVertex()
    tree.setRightNeighbor(of: root, to: child)
    _ = tree.leftNeighbor(of: root)
    _ = CompleteGraph(vertexCount: 3)
    _ = CompleteGraph(leftCount: 3, rightCount: 3)
    _ = CompleteGraph(vertices: ["a", "b"])
    _ = CompleteBipartiteGraph(leftCount: 2, rightCount: 3)
    _ = CycleGraph(vertexCount: 3)
    _ = PathGraph(vertexCount: 3)
    _ = StarGraph(leafCount: 3)
    _ = WheelGraph(spokeCount: 3)
    _ = LadderGraph(rungCount: 3)
    _ = HypercubeGraph(dimension: 3)
    _ = PetersenGraph()
}

@available(*, unavailable)
private func searchStrategies(graph: WeightedGraph<Int, UInt>) {
    _ = graph.shortestPath(from: 0, to: 1, using: .bidirectionalBFS())
    _ = graph.shortestPath(from: 0, to: 1, using: .widest(weight: .value))
    _ = graph.shortestPath(from: 0, to: 1, using: .minimax(weight: .value))
    _ = graph.shortestPath(from: 0, to: 1, using: .idaStar(weight: .value, heuristic: .uniform(0)))
}

@available(*, unavailable)
private func routing(graph: WeightedGraph<Int, UInt>) {
    _ = graph.paretoPaths(from: 0, to: 1, using: .multiObjectiveDijkstra(minimizing: .value, .unit))
    _ = graph.pathSolutions(from: 0, to: 1, using: .anytimeAStar(weight: .value, heuristic: .uniform(0)))
    _ = graph.pathSolutions(from: 0, to: 1, using: .araStar(weight: .value, heuristic: .uniform(0)))
    _ = graph.agentSchedules(for: [(0, 1)], using: .conflictBasedSearch(maximumSteps: 5))
    _ = graph.earliestArrival(from: 0, to: 1, using: .timeDependentDijkstra(departingAt: 3, arrival: { _, time in time + 1 }))
    _ = graph.shortestPath(from: 0, to: 1, using: .timeDependentDijkstra(departingAt: 3, arrival: { _, time in time + 1 }))
    _ = graph.shortestPath(from: 0, until: { $0 == 1 }, using: .timeDependentDijkstra(departingAt: 3, arrival: { _, time in time + 1 }))
    _ = graph.planner(from: 0, to: 1, using: .lpaStar(weight: .value))
    _ = graph.planner(from: 0, to: 1, using: .dStarLite(weight: .value, heuristic: { _, _ in UInt.zero }))
    _ = graph.paretoPaths(from: 0, to: 1, using: .multiObjectiveDijkstra(initial: 0, extending: { total, _ in total + 1 }, dominates: <))
    _ = graph.landmarks(count: 2, weight: .value)
    _ = graph.landmarks([0], weight: .value)
    _ = graph.planner(from: 0, to: 1, using: .dStarLite(weight: .value))
}

@available(*, unavailable)
private func routingResults(graph: WeightedGraph<Int, UInt>) {
    let index = graph.landmarks(count: 2, weight: .value)
    let _: [Int] = index.landmarks
    let _: UInt = graph.landmarks([0], weight: .value).heuristic(to: 1).maximum(with: .uniform(0)).estimatedCost(0, graph)
    let solutions = graph.pathSolutions(from: 0, to: 1, using: .araStar(heuristic: .uniform(0)).observing(.vertexExamined) { _ in })
    let _: [UInt] = solutions.map(\.cost)
    let iterator = graph.pathSolutions(from: 0, to: 1, using: .anytimeAStar(weight: .value, heuristic: .uniform(0)))
        .observing(.vertexExamined) { _ in }.makeIterator()
    let _: Bool? = iterator.next()?.isOptimal
    let routes = graph.paretoPaths(from: 0, to: 1, using: .multiObjectiveDijkstra(minimizing: .value, .value).observing(.vertexExamined) { _ in })
    let _: [[UInt]] = routes.map(\.costs)
    let typed = graph.paretoPaths(from: 0, to: 1, using: .multiObjectiveDijkstra(initial: 0, extending: { total, _ in total + 1 }, dominates: <))
    let _: [Int] = typed.observing(.vertexExamined) { _ in }.map(\.costs)
}

@available(*, unavailable)
private func incrementalPlanners(graph: WeightedGraph<Int, UInt>, edge: WeightedGraph<Int, UInt>.EdgeDescriptor) {
    let forward = graph.planner(from: 0, to: 1, using: .lpaStar().observing(.vertexExamined) { _ in })
    forward.moveGoal(to: 2)
    forward.setCost(nil, for: edge)
    forward.restoreCost(for: edge)
    _ = forward.path()?.vertices
    _ = forward.distance()

    let reverse = graph.planner(from: 0, to: 1, using: .dStarLite().observing(.vertexExamined) { _ in })
    reverse.moveStart(to: 2)
    reverse.setCost(1, for: edge)
    reverse.restoreCost(for: edge)
    _ = reverse.path()?.edges
    _ = reverse.distance()

    _ = graph.planner(from: 0, to: 1, using: LPAStar(weight: .value))
    _ = graph.planner(from: 0, to: 1, using: DStarLite(weight: .value))
}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    @available(*, unavailable)
    private func gridRoutes(grid: GridGraph, cell: GridGraph.Vertex) {
        _ = grid.shortestPath(from: cell, to: cell, using: .jumpPointSearch())
        _ = grid.waypoints(from: cell, to: cell, using: .thetaStar())

        func blocked(_ vertex: GridGraph.Vertex) -> Bool { vertex != cell }
        _ = grid.shortestPath(from: cell, to: cell, using: .jumpPointSearch(blocked: blocked))
        _ = grid.waypoints(from: cell, to: cell, using: .thetaStar(blocked: blocked))
        _ = grid.shortestPath(from: cell, to: cell, using: .jumpPointSearch { $0 == cell }.observing(.vertexExamined) { _ in })
        _ = grid.waypoints(from: cell, to: cell, using: .thetaStar { $0 == cell }.observing(.vertexExamined) { _ in })
    }
#endif
