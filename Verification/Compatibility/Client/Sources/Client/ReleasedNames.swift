import Graphs

// 0.12.0 spells these types differently. The other files use the current names, so this list is the whole
// change that a client needs. Later releases have the current names. Give their old names a block of their own.
#if RELEASED_0_12_0
    typealias BreadthFirstSearch<Graph: IncidenceGraph> = BFSSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias BreadthFirstSearchVisits<Graph: IncidenceGraph> = Graphs.BreadthFirstSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias DepthFirstSearch<Graph: IncidenceGraph> = DFSSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias DepthFirstSearchVisits<Graph: IncidenceGraph> = Graphs.DepthFirstSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias OrderedDepthFirstSearch<Graph: IncidenceGraph> = DFSOrderedSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias IterativelyDeepeningDepthFirstSearch<Graph: IncidenceGraph> = IterativelyDeepeningDFSSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias IterativelyDeepeningDepthFirstSearchVisits<Graph: IncidenceGraph> = IterativelyDeepeningDFSSearchIterator<Graph>
    where Graph.VertexDescriptor: Hashable
    typealias GraphPath<Vertex, Edge> = Path<Vertex, Edge>
    typealias IndexedEdgeStorage<Base: EdgeStorage> = CacheInOutEdges<Base>
    typealias MaximumFlowAlgorithm = MaxFlowAlgorithm
    typealias MaximumFlowResult<Vertex: Hashable, Edge: Hashable, Flow: AdditiveArithmetic & Comparable> = MaxFlowResult<Vertex, Edge, Flow>
    extension MaxFlowResult {
        init(
            flowValue: Flow,
            edgeFlows: [Edge: Flow],
            residualCapacities: [Edge: Flow],
            cutEdges: [Edge],
            sourceSideVertices: Set<Vertex>,
            sinkSideVertices: Set<Vertex>
        ) {
            self.init(
                flowValue: flowValue,
                edgeFlows: edgeFlows,
                residualCapacities: residualCapacities,
                minCutEdges: cutEdges,
                sourceSideVertices: sourceSideVertices,
                sinkSideVertices: sinkSideVertices
            )
        }
        var cutEdges: [Edge] { minCutEdges }
        func isCutEdge(_ edge: Edge) -> Bool { isMinCutEdge(edge) }
    }
    func hops<Graph>(_ distance: Graphs.BreadthFirstSearch<Graph>.Distance) -> Int? {
        if case .reachable(let depth) = distance { Int(depth) } else { nil }
    }
    extension VertexOrderingAlgorithm {
        func vertexOrder(in graph: Graph) -> [Graph.VertexDescriptor] { orderVertices(in: graph) }
    }
    extension ColoringAlgorithm {
        func coloring(in graph: Graph) -> GraphColoring<Graph.VertexDescriptor, Color> { color(graph: graph) }
    }
    extension CliqueDetectionAlgorithm {
        func cliques(in graph: Graph) -> CliqueDetectionResult<Graph.VertexDescriptor> { findCliques(in: graph) }
    }
    extension IndexedRootedTree {
        func contains(vertex: VertexDescriptor) -> Bool { contains(vertex) }
    }

    #if !CORE
        extension Graphs.Dijkstra {
            init(on graph: Graph, from source: Vertex, weight: CostDefinition<Graph, EdgeWeight>) {
                self.init(on: graph, from: source, edgeWeight: weight)
            }
        }
        extension Graphs.UniformCostSearch {
            init(on graph: Graph, from source: Vertex, weight: CostDefinition<Graph, EdgeWeight>) {
                self.init(on: graph, from: source, edgeWeight: weight)
            }
        }
        extension Graphs.AStar {
            init(
                on graph: Graph,
                from source: Vertex,
                weight: CostDefinition<Graph, EdgeWeight>,
                heuristic: Heuristic<Graph, HScore>,
                calculateTotalCost: @escaping (EdgeWeight.Distance, HScore) -> FScore
            ) {
                self.init(on: graph, from: source, edgeWeight: weight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
            }
        }
        typealias Dijkstra<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> = DijkstraSearch<Graph, EdgeWeight>
        typealias DijkstraVisits<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> = Graphs.Dijkstra<Graph, EdgeWeight>
        where Graph.VertexDescriptor: Hashable
        typealias UniformCostSearch<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> = UniformCostSearchAlgorithm<Graph, EdgeWeight>
        where Graph.VertexDescriptor: Hashable
        typealias UniformCostSearchVisits<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> = Graphs.UniformCostSearch<Graph, EdgeWeight>
        where Graph.VertexDescriptor: Hashable
        typealias AStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight, HScore: AdditiveArithmetic, FScore: Comparable> =
            AStarSearch<Graph, EdgeWeight, HScore, FScore> where Graph.VertexDescriptor: Hashable
        typealias AStarVisits<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight, HScore: AdditiveArithmetic, FScore: Comparable> =
            Graphs.AStar<Graph, EdgeWeight, HScore, FScore> where Graph.VertexDescriptor: Hashable
        typealias Dial<Graph: IncidenceGraph> = DialShortestDistances<Graph>
        typealias DialVisits<Graph: IncidenceGraph> = DialSearch<Graph> where Graph.VertexDescriptor: Hashable
        typealias DepthFirstAllPaths<Graph: IncidenceGraph> = DFSAllPathsAlgorithm<Graph> where Graph.VertexDescriptor: Hashable
        typealias DepthFirstConnectedComponents<Graph: IncidenceGraph & VertexListGraph> = DFSConnectedComponents<Graph>
        where Graph.VertexDescriptor: Hashable
        typealias SimplePaths<Graph: IncidenceGraph> = Graphs.DFSAllPaths<Graph> where Graph.VertexDescriptor: Hashable
        typealias TarjanStronglyConnectedComponents<Graph: IncidenceGraph & VertexListGraph> = Tarjan<Graph> where Graph.VertexDescriptor: Hashable
    #endif

    #if FULL
        extension CycleGraph {
            init(vertexCount: Int) { self.init(n: vertexCount) }
        }
        extension PathGraph {
            init(vertexCount: Int) { self.init(n: vertexCount) }
        }
        extension StarGraph {
            init(leafCount: Int) { self.init(n: leafCount) }
            var hub: Int { center }
        }
        extension WheelGraph {
            init(spokeCount: Int) { self.init(n: spokeCount) }
        }
        extension LadderGraph {
            init(rungCount: Int) { self.init(n: rungCount) }
        }
        extension CompleteGraph where Vertex == Int {
            init(vertexCount: Int) { self.init(count: vertexCount) }
            init(leftCount: Int, rightCount: Int) { self.init(m: leftCount, n: rightCount) }
        }
        extension CompleteBipartiteGraph {
            init(leftCount: Int, rightCount: Int) { self.init(m: leftCount, n: rightCount) }
        }
        extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
            func coloring() -> GraphColoring<VertexDescriptor, Int> { colorGraph() }
            func coloring<Color>(using algorithm: some ColoringAlgorithm<Self, Color>) -> GraphColoring<VertexDescriptor, Color> {
                colorGraph(using: algorithm)
            }
            func coloring(storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Int?>) -> ColoringSummary {
                colorGraph(storingIn: &colors)
            }
            func coloring<Color>(
                storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Color?>,
                using algorithm: some ColoringAlgorithm<Self, Color>
            ) -> ColoringSummary {
                colorGraph(storingIn: &colors, using: algorithm)
            }
            func cliques() -> CliqueDetectionResult<VertexDescriptor> { findCliques() }
            func cliques(using algorithm: some CliqueDetectionAlgorithm<Self>) -> CliqueDetectionResult<VertexDescriptor> {
                findCliques(using: algorithm)
            }
        }
        extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
            func communities() -> CommunityDetectionResult<VertexDescriptor> { detectCommunities() }
            func communities(using algorithm: some CommunityDetectionAlgorithm<Self>) -> CommunityDetectionResult<VertexDescriptor> {
                detectCommunities(using: algorithm)
            }
        }
        extension IncidenceGraph where Self: VertexListGraph & BidirectionalGraph, VertexDescriptor: Hashable {
            func vertexOrder() -> VertexOrdering<VertexDescriptor> { orderVertices() }
            func vertexOrder(using algorithm: some VertexOrderingAlgorithm<Self>) -> VertexOrdering<VertexDescriptor> {
                orderVertices(using: algorithm)
            }
        }
        extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
            func hasHamiltonianCycle(using search: some HamiltonianCycleAlgorithm<Self>) -> Bool {
                hasHamiltonianCycle(using: .standard(), oreAlgorithm: .standard(), cycleAlgorithm: search)
            }
            func hasHamiltonianPath(using search: some HamiltonianPathAlgorithm<Self>) -> Bool {
                hasHamiltonianPath(using: .standard(), oreAlgorithm: .standard(), pathAlgorithm: search)
            }
        }
        typealias LPAStar<Graph: BidirectionalGraph, EdgeWeight: NonnegativeWeight> = LifelongPlanningAStar<Graph, EdgeWeight>
        where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable
        typealias ARAStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> = AnytimeRepairingAStar<Graph, EdgeWeight>
        where Graph.VertexDescriptor: Hashable, EdgeWeight.Distance: FixedWidthInteger
        typealias PageRank<Graph: IncidenceGraph & VertexListGraph> = PageRankCentrality<Graph> where Graph.VertexDescriptor: Hashable
        typealias Louvain<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> = LouvainCommunityDetection<Graph>
        where Graph.VertexDescriptor: Hashable
        typealias BronKerbosch<Graph: IncidenceGraph & VertexListGraph> = BronKerboschCliqueDetection<Graph> where Graph.VertexDescriptor: Hashable
        typealias VF2<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> = VF2Isomorphism<Graph> where Graph.VertexDescriptor: Hashable
        typealias WeisfeilerLehman<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> = WeisfeilerLehmanIsomorphism<Graph>
        where Graph.VertexDescriptor: Hashable
        typealias BacktrackingHamiltonianPath<Graph: IncidenceGraph & VertexListGraph> = BacktrackingHamiltonian<Graph>
        where Graph.VertexDescriptor: Hashable
        typealias LPAStarPlanner<Graph: BidirectionalGraph, EdgeWeight: NonnegativeWeight> = LifelongPlanningPlanner<Graph, EdgeWeight>
        where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable
        extension Kruskal {
            init(weight: CostDefinition<Graph, Weight>) { self.init(edgeWeight: weight) }
        }
        extension Prim {
            init(weight: CostDefinition<Graph, Weight>) { self.init(edgeWeight: weight) }
        }
        extension Boruvka {
            init(weight: CostDefinition<Graph, Weight>) { self.init(edgeWeight: weight) }
        }
        extension StoerWagner {
            init(weight: CostDefinition<Graph, Weight>) { self.init(edgeWeight: weight) }
        }
    #endif
#endif

// Earlier releases put each operation directly on the graph.
#if FULL && (RELEASED_0_13_0 || RELEASED_0_12_0)
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        var hamiltonian: ReleasedHamiltonianQueries<Self> { .init(graph: self) }
    }

    struct ReleasedHamiltonianQueries<G: IncidenceGraph & VertexListGraph> where G.VertexDescriptor: Hashable {
        let graph: G

        func path(from source: G.VertexDescriptor, using strategy: some HamiltonianPathAlgorithm<G>) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
            graph.hamiltonianPath(from: source, using: strategy)
        }

        func cycle(using strategy: some HamiltonianCycleAlgorithm<G>) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
            graph.hamiltonianCycle(using: strategy)
        }
    }

    extension ReleasedHamiltonianQueries where G: BidirectionalGraph {
        func satisfiesDirac() -> Bool { graph.satisfiesDirac() }
        func satisfiesOre() -> Bool { graph.satisfiesOre() }
        func satisfiesDirac(using strategy: some DiracPropertyAlgorithm<G>) -> Bool { graph.satisfiesDirac(using: strategy) }
        func satisfiesOre(using strategy: some OrePropertyAlgorithm<G>) -> Bool { graph.satisfiesOre(using: strategy) }
        func hasPath() -> Bool { graph.hasHamiltonianPath() }
        func hasCycle() -> Bool { graph.hasHamiltonianCycle() }
        func hasPath(using strategy: some HamiltonianPathAlgorithm<G>) -> Bool { graph.hasHamiltonianPath(using: strategy) }
        func hasCycle(using strategy: some HamiltonianCycleAlgorithm<G>) -> Bool { graph.hasHamiltonianCycle(using: strategy) }
    }
#endif

#if RELEASED_0_13_0 || RELEASED_0_12_0
    extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        var eulerian: ReleasedEulerianQueries<Self> { .init(graph: self) }
    }

    struct ReleasedEulerianQueries<G: BidirectionalGraph & VertexListGraph> where G.VertexDescriptor: Hashable {
        let graph: G

        func hasPath() -> Bool { graph.hasEulerianPath() }
        func hasCycle() -> Bool { graph.hasEulerianCycle() }
        func hasPath(using strategy: some ConnectedPropertyAlgorithm<G>) -> Bool { graph.hasEulerianPath(using: strategy) }
        func hasCycle(using strategy: some ConnectedPropertyAlgorithm<G>) -> Bool { graph.hasEulerianCycle(using: strategy) }

        #if FULL
            func path() -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? { graph.eulerianPath() }
            func cycle() -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? { graph.eulerianCycle() }

            func path(using strategy: some EulerianPathAlgorithm<G>) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
                graph.eulerianPath(using: strategy)
            }

            func cycle(using strategy: some EulerianCycleAlgorithm<G>) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
                graph.eulerianCycle(using: strategy)
            }
        #endif
    }
#endif

#if RELEASED_0_14_0
    #if FULL
        extension IncidenceGraph where Self: EdgeListGraph & VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
            func flow(from source: VertexDescriptor, to sink: VertexDescriptor) -> ReleasedFlowQueries<Self> {
                .init(graph: self, source: source, sink: sink)
            }
        }

        struct ReleasedFlowQueries<G: IncidenceGraph & EdgeListGraph & VertexListGraph>
        where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
            let graph: G
            let source: G.VertexDescriptor
            let sink: G.VertexDescriptor

            func maximum<A: MaximumFlowAlgorithm>(using strategy: A) -> MaximumFlowResult<G.VertexDescriptor, G.EdgeDescriptor, A.Flow>
            where A.Graph == G {
                graph.maximumFlow(from: source, to: sink, using: strategy)
            }

            func maximum<A: MaximumFlowAlgorithm>(
                storingEdgeFlowsIn flows: inout some MutablePropertyMap<G.EdgeDescriptor, A.Flow>, using strategy: A
            ) -> A.Flow where A.Graph == G {
                graph.maximumFlow(from: source, to: sink, storingEdgeFlowsIn: &flows, using: strategy)
            }

            func minimumCost<A: MinimumCostFlowAlgorithm>(
                demand: A.Value? = nil, using strategy: A
            ) -> MinimumCostFlowResult<G.VertexDescriptor, G.EdgeDescriptor, A.Value> where A.Graph == G {
                graph.minimumCostFlow(from: source, to: sink, demand: demand, using: strategy)
            }
        }

        extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
            var distanceMetrics: Self { self }
        }
    #endif

    extension IncidenceGraph {
        func shortestDistance(from source: VertexDescriptor, to destination: VertexDescriptor) -> Int?
        where VertexDescriptor: Hashable {
            unweightedDistance(from: source, to: destination)
        }

        func shortestDistance<M: MutablePropertyMap<VertexDescriptor, Int?>>(
            from source: VertexDescriptor, to destination: VertexDescriptor, storingIn map: inout M
        ) -> Int? where VertexDescriptor: Equatable {
            unweightedDistance(from: source, to: destination, storingIn: &map)
        }

        func shortestDistances<M: MutablePropertyMap<VertexDescriptor, Int?>>(
            from source: VertexDescriptor, storingIn map: inout M
        ) {
            unweightedDistances(from: source, storingIn: &map)
        }

        func shortestDistance(from source: VertexDescriptor, until isGoal: (VertexDescriptor) -> Bool) -> Int?
        where VertexDescriptor: Hashable {
            shortestDistance(from: source, until: isGoal, using: .bfs())
        }

        func fromAnyOf(_ sources: [VertexDescriptor]) -> ReleasedMultiSourceQueries<Self> {
            .init(graph: self, sources: sources)
        }
    }

    struct ReleasedMultiSourceQueries<G: IncidenceGraph> {
        let graph: G
        let sources: [G.VertexDescriptor]

        func search<A: MultiSourceSearchAlgorithm>(using strategy: A) -> MultiSourceVisits<A.SearchSequence, A.Distance> where A.Graph == G {
            graph.search(fromAnyOf: sources, using: strategy)
        }

        func shortestDistance<A: MultiSourceSearchAlgorithm>(to destination: G.VertexDescriptor, using strategy: A) -> A.Distance?
        where A.Graph == G {
            graph.shortestDistance(fromAnyOf: sources, to: destination, using: strategy)
        }

        func shortestDistance(until isGoal: (G.VertexDescriptor) -> Bool) -> Int? where G.VertexDescriptor: Hashable {
            graph.shortestDistance(fromAnyOf: sources, until: isGoal, using: .bfs())
        }

        func shortestDistances<A: MultiSourceSearchAlgorithm>(using strategy: A) -> [G.VertexDescriptor: A.Distance]
        where A.Graph == G, G.VertexDescriptor: Hashable {
            graph.shortestDistances(fromAnyOf: sources, using: strategy)
        }

        func shortestDistances<A: MultiSourceSearchAlgorithm, M: MutablePropertyMap<G.VertexDescriptor, A.Distance?>>(
            storingIn map: inout M, using strategy: A
        ) where A.Graph == G {
            graph.shortestDistances(fromAnyOf: sources, storingIn: &map, using: strategy)
        }

        func shortestDistances<M: MutablePropertyMap<G.VertexDescriptor, Int?>>(storingIn map: inout M) {
            graph.unweightedDistances(fromAnyOf: sources, storingIn: &map)
        }

        func reachableVertices() -> Set<G.VertexDescriptor> where G.VertexDescriptor: Hashable {
            graph.reachableVertices(fromAnyOf: sources)
        }

        func reachableVertices(using strategy: some TraversalAlgorithm<G>) -> Set<G.VertexDescriptor> where G.VertexDescriptor: Hashable {
            graph.reachableVertices(fromAnyOf: sources, using: strategy)
        }
    }
#endif

#if RELEASED_0_14_0 || RELEASED_0_13_0 || RELEASED_0_12_0
    extension IncidenceGraph where VertexDescriptor: Hashable {
        var components: ReleasedComponentQueries<Self> { .init(graph: self) }
    }

    struct ReleasedComponentQueries<G: IncidenceGraph> where G.VertexDescriptor: Hashable {
        let graph: G

        func weak(using algorithm: some ConnectedComponentsAlgorithm<G>) -> ConnectedComponentsResult<G.VertexDescriptor> {
            graph.connectedComponents(using: algorithm)
        }

        func strong(using algorithm: some StronglyConnectedComponentsAlgorithm<G>) -> StronglyConnectedComponentsResult<G.VertexDescriptor> {
            graph.stronglyConnectedComponents(using: algorithm)
        }
    }
#endif

#if RELEASED_0_14_0 || RELEASED_0_13_0 || RELEASED_0_12_0
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        var allPairs: ReleasedAllPairsQueries<Self> { .init(graph: self) }
    }

    struct ReleasedAllPairsQueries<G: IncidenceGraph & VertexListGraph> where G.VertexDescriptor: Hashable {
        let graph: G

        func shortestPaths<W: AdditiveArithmetic & Comparable>(
            using strategy: some ShortestPathsForAllPairsAlgorithm<G, W>
        ) -> AllPairsShortestPaths<G.VertexDescriptor, G.EdgeDescriptor, W> {
            graph.shortestPathsForAllPairs(using: strategy)
        }

        func shortestPaths<W: AdditiveArithmetic & Comparable>(
            repeating strategy: some SingleSourceShortestPathAlgorithm<G, W>
        ) -> AllPairsShortestPaths<G.VertexDescriptor, G.EdgeDescriptor, W> {
            graph.shortestPathsForAllPairs(using: strategy.allPairs())
        }

        func distanceRows<D>(
            using strategy: some ShortestDistancesAlgorithm<G, D>
        ) -> some Sequence<DistanceRow<G.VertexDescriptor, D>> {
            graph.distanceRows(using: strategy)
        }

        func shortestPathRows<W: AdditiveArithmetic & Comparable>(
            using strategy: some SingleSourceShortestPathAlgorithm<G, W>
        ) -> some Sequence<SingleSourceShortestPaths<G.VertexDescriptor, G.EdgeDescriptor, W>> {
            graph.shortestPathRows(using: strategy)
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        func verify(bipartition sides: (left: some Sequence<VertexDescriptor>, right: some Sequence<VertexDescriptor>)) throws {
            try verifyBipartition(left: sides.left, right: sides.right)
        }

        func verify(oddCycle vertices: [VertexDescriptor]) throws {
            try verifyOddCycle(vertices)
        }
    }
#endif
