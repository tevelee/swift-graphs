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

// 0.14 grouped tours and graph products. Earlier releases used the direct calls.
#if RELEASED_0_14_0
    extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        func hasEulerianPath() -> Bool { eulerian.hasPath() }
        func hasEulerianCycle() -> Bool { eulerian.hasCycle() }
        func hasEulerianPath(using strategy: some ConnectedPropertyAlgorithm<Self>) -> Bool { eulerian.hasPath(using: strategy) }
        func hasEulerianCycle(using strategy: some ConnectedPropertyAlgorithm<Self>) -> Bool { eulerian.hasCycle(using: strategy) }

        #if FULL
            func eulerianPath() -> GraphPath<VertexDescriptor, EdgeDescriptor>? { eulerian.path() }
            func eulerianCycle() -> GraphPath<VertexDescriptor, EdgeDescriptor>? { eulerian.cycle() }
            func eulerianPath(using strategy: some EulerianPathAlgorithm<Self>) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
                eulerian.path(using: strategy)
            }
            func eulerianCycle(using strategy: some EulerianCycleAlgorithm<Self>) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
                eulerian.cycle(using: strategy)
            }

            func satisfiesDirac() -> Bool { hamiltonian.satisfiesDirac() }
            func satisfiesOre() -> Bool { hamiltonian.satisfiesOre() }
            func hasHamiltonianCycle() -> Bool { hamiltonian.hasCycle() }
            func hasHamiltonianPath() -> Bool { hamiltonian.hasPath() }
            func hasHamiltonianCycle(using strategy: some HamiltonianCycleAlgorithm<Self>) -> Bool { hamiltonian.hasCycle(using: strategy) }
            func hasHamiltonianPath(using strategy: some HamiltonianPathAlgorithm<Self>) -> Bool { hamiltonian.hasPath(using: strategy) }
        #endif
    }

    #if FULL
        extension BidirectionalGraph where VertexDescriptor: Hashable {
            func satisfiesDirac(using strategy: some DiracPropertyAlgorithm<Self>) -> Bool { hamiltonian.satisfiesDirac(using: strategy) }
            func satisfiesOre(using strategy: some OrePropertyAlgorithm<Self>) -> Bool { hamiltonian.satisfiesOre(using: strategy) }
        }
        extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
            func hamiltonianPath(from start: VertexDescriptor, using strategy: some HamiltonianPathAlgorithm<Self>)
                -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
                hamiltonian.path(from: start, using: strategy)
            }
            func hamiltonianCycle(using strategy: some HamiltonianCycleAlgorithm<Self>) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
                hamiltonian.cycle(using: strategy)
            }
        }
    #endif

    #if !CORE
        extension IncidenceGraph where VertexDescriptor: Hashable {
            func cartesianProduct<H: IncidenceGraph>(with other: H) -> CartesianProductGraph<Self, H> where H.VertexDescriptor: Hashable {
                products(with: other).cartesian()
            }
            func tensorProduct<H: IncidenceGraph>(with other: H) -> TensorProductGraph<Self, H> where H.VertexDescriptor: Hashable {
                products(with: other).tensor()
            }
            func strongProduct<H: IncidenceGraph>(with other: H) -> StrongProductGraph<Self, H> where H.VertexDescriptor: Hashable {
                products(with: other).strong()
            }
            func lexicographicProduct<H: IncidenceGraph & VertexListGraph>(with other: H) -> LexicographicProductGraph<Self, H> where H.VertexDescriptor: Hashable {
                products(with: other).lexicographic()
            }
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

        func shortestDistance(fromAnyOf sources: [VertexDescriptor], until isGoal: (VertexDescriptor) -> Bool) -> Int?
        where VertexDescriptor: Hashable {
            shortestDistance(fromAnyOf: sources, until: isGoal, using: .bfs())
        }

        func shortestDistances<M: MutablePropertyMap<VertexDescriptor, Int?>>(fromAnyOf sources: [VertexDescriptor], storingIn map: inout M) {
            unweightedDistances(fromAnyOf: sources, storingIn: &map)
        }
    }
#endif

#if RELEASED_0_14_0 || RELEASED_0_13_0 || RELEASED_0_12_0
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        func shortestPathsForAllPairs<W: AdditiveArithmetic & Comparable>(
            repeating strategy: some SingleSourceShortestPathAlgorithm<Self, W>
        ) -> AllPairsShortestPaths<VertexDescriptor, EdgeDescriptor, W> {
            shortestPathsForAllPairs(using: strategy.allPairs())
        }

        func verify(bipartition sides: (left: some Sequence<VertexDescriptor>, right: some Sequence<VertexDescriptor>)) throws {
            try verifyBipartition(left: sides.left, right: sides.right)
        }

        func verify(oddCycle vertices: [VertexDescriptor]) throws {
            try verifyOddCycle(vertices)
        }
    }
#endif

#if RELEASED_0_12_0 || RELEASED_0_13_0 || RELEASED_0_14_0
    // The released graph queries returned the saved data directly.
    extension SingleSourceShortestPaths {
        var unbound: Self { self }
    }
    extension ShortestPathsWithAllPredecessors {
        var unbound: Self { self }
    }
#endif
