import Graphs

#if CORE
    // This conformance only exists with Pathfinding disabled. Binding its
    // result also verifies that SwiftPM really built the Core dependency.
    func search<G: IncidenceGraph, Cost>(
        _ algorithm: DisabledAlgorithm<G, Cost>,
        from source: G.VertexDescriptor,
        in graph: G
    ) -> EmptyCollection<G.VertexDescriptor> where G.VertexDescriptor: Hashable {
        let visits: DisabledAlgorithm<G, Cost>.SearchSequence = algorithm.search(from: source, in: graph, observation: nil)
        return visits
    }
#endif

func searchFactories() {
    let graph = WeightedGraph<Int, UInt> {
        (0, 2, 8)
        (0, 1, 2)
        (1, 2, 3)
    }
    let visited = Array(graph.search(from: 0, using: .bfs()).map(\.currentVertex))
    precondition(visited == [0, 2, 1])
    precondition(graph.shortestPath(from: 0, to: 2, using: .bfs())?.vertices == [0, 2])
    precondition(graph.shortestDistance(from: 0, to: 2, using: .bfs()) == 1)
    precondition(graph.shortestPathCount(from: 0, to: 2, using: .bfs()) == 1)
    precondition(graph.traverse(from: 0, using: .bfs()).vertices == [0, 2, 1])
    #if !CORE
        let cheapest = graph.shortestPath(from: 0, to: 2, using: .dijkstra(weight: .value))
        precondition(cheapest?.vertices == [0, 1, 2])
        let row = graph.shortestDistances(from: 0, using: .dijkstra(weight: .value))
        precondition(row[2] == 5)
        precondition(graph.shortestPath(from: 0, to: 2, using: .uniformCostSearch(weight: .value))?.vertices == cheapest?.vertices)
        precondition(graph.shortestDistance(from: 0, to: 2, using: .uniformCostSearch(weight: .value)) == 5)
        precondition(graph.shortestPath(from: 0, to: 2, using: .bellmanFord(weight: .value))?.vertices == cheapest?.vertices)
        precondition(graph.shortestDistance(from: 0, to: 2, using: .bellmanFord(weight: .value)) == 5)
        precondition(graph.shortestPath(from: 0, to: 2, using: .spfa(weight: .value))?.vertices == cheapest?.vertices)
        precondition(graph.shortestDistance(from: 0, to: 2, using: .spfa(weight: .value)) == 5)
        let binary = WeightedGraph<Int, Int> { (0, 1, 1) }
        precondition(binary.shortestDistance(from: 0, to: 1, using: .dial(maximumEdgeWeight: 1, weight: .value)) == 1)
        precondition(binary.shortestDistance(from: 0, to: 1, using: .zeroOneBFS(weight: .value)) == 1)
        precondition(graph.shortestDistance(from: 0, to: 2, using: .aStar(weight: .value, heuristic: .uniform(0))) == 5)
    #endif
    print("Verified \(#function)")
}

func dagAndDeepeningFactories() {
    #if !CORE
        let graph = WeightedGraph<Int, Int> {
            (0, 1, -2)
            (1, 2, 1)
            (0, 2, 3)
        }
        let dag = graph.acyclicView()!
        #if !RELEASED_0_12_0
            precondition(dag.checkedShortestDistances(from: 0, weight: .value)?[2] == -1)
            precondition(dag.checkedLongestDistances(from: 0, weight: .value)?[2] == 3)
        #endif
        let shortest = dag.shortestPath(from: 0, to: 2, using: .dag(weight: .value))
        let longest = dag.longestPath(from: 0, to: 2, using: .dag(weight: .value))
        let distances = dag.shortestDistances(from: 0, using: .dag(weight: .value))
        precondition(shortest?.vertices == [0, 1, 2])
        precondition(longest?.vertices == [0, 2])
        precondition(distances == [0: 0, 1: -2, 2: -1])
    #endif
    let chain = InlineGraph(edges: [(0, 1), (1, 2)])
    let visits = chain.search(from: 0, using: .iterativelyDeepeningDFS(maxDepth: 1))
    let traversal = chain.traverse(from: 0, using: .iterativelyDeepeningDFS())
    precondition(visits.map(\.currentVertex) == [0, 1])
    precondition(traversal.vertices == [0, 1, 2])
    print("Verified \(#function)")
}

func goalFactories() {
    let graph = WeightedGraph<Int, UInt> {
        (0, 2, 4)
        (0, 1, 1)
        (1, 2, 1)
    }
    let hops = graph.shortestPath(from: 0, until: { $0 == 2 }, using: .bfs())
    let ties = graph.allShortestPaths(from: 0, until: { $0 == 2 }, using: .bfs().recordingAllPredecessors())
    precondition(hops?.vertices == [0, 2])
    precondition(ties.map(\.vertices) == [[0, 2]])
    #if RELEASED_0_14_0
        let paths = graph.shortestPathSequence(from: 0, to: 2)
    #elseif !RELEASED_0_12_0 && !RELEASED_0_13_0
        let paths = graph.lazy.allShortestPaths(from: 0, to: 2)
    #endif
    #if !RELEASED_0_12_0 && !RELEASED_0_13_0
        precondition(Array(paths).map(\.vertices) == [[0, 2]])
        #if !CORE
            #if RELEASED_0_14_0
                let weighted = graph.shortestPathSequence(from: 0, to: 2, weight: .value)
            #else
                let weighted = graph.lazy.allShortestPaths(from: 0, to: 2, weight: .value)
            #endif
            precondition(Array(weighted).map(\.vertices) == [[0, 1, 2]])
        #endif
    #endif
    #if !CORE
        let cheapest = graph.shortestPath(from: 0, until: { $0 == 2 }, using: .dijkstra(weight: .value))
        precondition(cheapest?.vertices == [0, 1, 2])
        let informed = graph.shortestPath(
            from: 0,
            until: { $0 == 2 },
            using: .aStar(weight: .value, heuristic: .uniform(UInt(0)), calculateTotalCost: +)
        )
        let uniform = graph.shortestPath(from: 0, until: { $0 == 2 }, using: .uniformCostSearch(weight: .value))
        let alternatives = graph.allShortestPaths(from: 0, until: { $0 == 2 }, using: .backtrackingDijkstra(weight: .value))
        precondition(informed?.vertices == cheapest?.vertices && uniform?.vertices == cheapest?.vertices)
        precondition(alternatives.map(\.vertices) == [[0, 1, 2]])

        let binary = WeightedGraph<Int, Int> { (0, 1, 1) }
        let dial = binary.shortestPath(from: 0, until: { $0 == 1 }, using: .dial(maximumEdgeWeight: 1, weight: .value))
        let deque = binary.allShortestPaths(from: 0, until: { $0 == 1 }, using: .zeroOneBFS(weight: .value).recordingAllPredecessors())
        precondition(dial?.vertices == [0, 1] && deque.map(\.vertices) == [[0, 1]])
    #endif
    print("Verified \(#function)")
}

func graphProperties() {
    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    precondition(!graph.isCyclic(using: .dfs()))
    precondition(graph.isConnected(using: .dfs()))
    precondition(graph.isBipartite(using: .dfs()))
    precondition(graph.isTree(using: .dfs()))
    precondition(graph.bipartition(using: .bfs()) != nil)
    let indexed = graph.indexingIncomingEdges()
    precondition(indexed.hasEulerianPath() && !indexed.hasEulerianCycle())
    precondition(indexed.hasEulerianPath(using: .bfs()) && !indexed.hasEulerianCycle(using: .dfs()))

    // Results can be read without the names that were removed.
    let coloring = GraphColoring(vertexColors: ["a": 0, "b": 1, "c": 0], isProper: true)
    precondition(coloring.colorCount == 2)
    let groups = CliqueDetectionResult(cliques: [["a", "b", "c"], ["b", "d"]])
    precondition(groups.maximumCliques.first?.count == 3)
    #if RELEASED_0_12_0
        precondition(groups.isClique(["d", "b"]) && !groups.isClique(["a", "b"]))
    #else
        precondition(groups.contains(clique: ["d", "b"]) && !groups.contains(clique: ["a", "b"]))
    #endif
    let roads = WeightedGraph<Int, Int> { (0, 1, 2) }
    let forest = MinimumSpanningForest(in: roads, vertices: [0, 1], edges: Array(roads.edges()), totalWeight: 2)!
    precondition(forest.totalWeight == 2)
    let tree = MinimumSpanningTree(in: roads, vertices: [0, 1], edges: Array(roads.edges()), totalWeight: 2)!
    precondition(tree.totalWeight == 2)
    print("Verified \(#function)")
}

func inducedCuts() {
    func departures<G: IncidenceGraph>(_ graph: G, from vertex: G.VertexDescriptor) -> some Sequence<G.EdgeDescriptor>
    where G.VertexDescriptor: Hashable {
        graph.induced(by: [vertex]).edgesLeaving()
    }

    func arrivals<G: BidirectionalGraph>(_ graph: G, at vertex: G.VertexDescriptor) -> some Sequence<G.EdgeDescriptor>
    where G.VertexDescriptor: Hashable {
        graph.induced(by: [vertex]).edgesEntering()
    }

    let roads = WeightedGraph<Int, Int> {
        (0, 1, 2)
        (1, 1, 3)
        (1, 2, 5)
        (1, 2, 7)
    }
    let incoming = arrivals(roads, at: 1)
    let outgoing = departures(roads, from: 1)
    precondition(incoming.map { roads[$0] } == [2])
    precondition(outgoing.map { roads[$0] } == [5, 7])
    precondition(Array(arrivals(roads.reversed(), at: 1)) == Array(outgoing))
    precondition(Array(departures(roads.reversed(), from: 1)) == Array(incoming))
    print("Verified \(#function)")
}

func visitProperties() {
    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    let visit = graph.search(from: 0, using: .dfs()).first { $0.currentVertex == 2 }!
    enum Traversed: EdgeProperty { static let defaultValue = false }
    var vertices = graph.makeVertexMap(default: VertexPropertyValues())
    var edges = graph.makeEdgeMap(default: EdgePropertyValues())
    vertices[2][visit.depthProperty] = visit.depth()
    let last = visit.predecessorEdge(of: 2)!
    edges[last][Traversed.self] = true
    precondition(vertices[2][visit.depthProperty] == 2 && vertices[1][visit.depthProperty] == nil)
    precondition(edges[last][Traversed.self] && !edges[SimpleEdge(source: 0, destination: 1)][Traversed.self])
    precondition(visit.propertyMap[2][visit.depthProperty] == visit.depth())
    print("Verified \(#function)")
}

func derivedProperties() {
    func read<G: PropertyGraph & EdgeListGraph>(_ graph: G) {
        precondition(graph.edgeCount == 1)
    }
    var graph = AdjacencyList()
    let a = graph.addVertex()
    let b = graph.addVertex()
    graph.addEdge(from: a, to: b)
    read(graph.rootedForest()!)
    read(graph.rooted(at: a)!)
    #if !CORE
        read(graph.acyclicView()!)
    #endif
    let lines = graph.undirected()
    let tree = lines.tree()!
    read(tree)
    read(lines.forest()!)
    precondition(tree.distanceSums() == [a: 1, b: 1])
    precondition(tree.eccentricities().diameter == .finite(1))
    let sizes = tree.rerootedValues(initial: { _ in 1 }, combining: +, across: { value, _ in value })
    precondition(sizes == [a: 2, b: 2])
    #if FULL
        read(graph.minimumSpanningForest(weight: .uniform(1)))
        read(graph.minimumSpanningTree(weight: .uniform(1))!)
        let scores = graph.centrality(using: .pageRank())
        precondition(scores.centrality(for: b) > scores.centrality(for: a))
    #endif
    print("Verified \(#function)")
}

adjacencyStorage()
labeledEdges()
customGraph()
try customBinaryGraph()
searchFactories()
#if !CORE
    factoryReferences()
#endif
observedRoutes()
observedDistances()
pricedFlows()
graphSequences()
savedTies()
dagAndDeepeningFactories()
goalFactories()
graphProperties()
inducedCuts()
hopMaps()
partitionClusters()
diagramArrowheads()
graphCapabilities()
composedViews()
memoizedRows()
try boundRoutes()
graphInputs()
try savedGraphs()
visitProperties()
derivedProperties()
strategyEvents()
strategyNames()
openEvents()
neighborDirection()
storedCollections()
derivedGraphs()
planarGraphs()
hamiltonianConditions()
searchRoutes()
vertexQueries()
queryNames()
costReaders()
hopCounts()
minimumCuts()
costLiterals()

#if FULL
    func tourFactories() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)
        graph.addEdge(from: c, to: a)
        precondition(graph.eulerianPath()?.edges.count == 3 && graph.eulerianCycle()?.edges.count == 3)
        precondition(graph.eulerianPath(using: .hierholzer())?.edges.count == 3)
        precondition(graph.eulerianCycle(using: .hierholzer())?.edges.count == 3)
        precondition(graph.hamiltonianPath(from: a, using: .backtracking()) != nil)
        precondition(graph.hamiltonianCycle(using: .backtracking()) != nil)
        precondition(graph.hamiltonianCycle(using: .heuristic()) != nil)
        print("Verified \(#function)")
    }

    assignmentObjectives()
    tourFactories()
    observedFlows()
    optimizationQueries()
    scaleFreeGraphs()
    randomModels()
    graphFamilies()
    distanceMetrics()
    print("Full client passed")
#elseif CORE
    print("Core client passed")
#else
    print("Default client passed")
#endif
