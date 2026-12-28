import CompletionTesting
import Testing

@Suite(.completion(format: .signatures, origins: .conflicts, imports: ["Graphs"], record: .never))
struct GraphMemberCompletionTests {
    private func graphMember(_ completion: Completion) -> Bool {
        completion.module == "Graphs"
    }

    private func client(_ expression: String) -> String {
        "func test(_ graph: WeightedGraph<Int, UInt>) { _ = \(expression) }"
    }

    @Test func genericGraph() {
        assertCompletions(matching: graphMember) {
            "func test<G: Graph>(_ graph: G) { _ = graph.1️⃣ }"
        } matches: {
            """
            costs(cost: CostDefinition<Graph, Value>) → ComputedPropertyMap<G.EdgeDescriptor, Value>
            edgeMap(read: (G.EdgeDescriptor) -> Value) → ComputedPropertyMap<G.EdgeDescriptor, Value>
            vertexMap(read: (G.VertexDescriptor) -> Value) → ComputedPropertyMap<G.VertexDescriptor, Value>
            withEdgeProperty(compute: (G.EdgeDescriptor, Graph) -> Sendable) → ComputedEdgePropertyGraph<Graph, EdgeProperty>
            withEdgeProperty(for: EdgeProperty.Type, compute: (G.EdgeDescriptor, Graph) -> Sendable) → ComputedEdgePropertyGraph<Graph, EdgeProperty>
            withTaskCancellation(body: (CancellableGraphView<Graph>) throws -> Result) throws → Result
            withVertexProperty(compute: (G.VertexDescriptor, Graph) -> Sendable) → ComputedVertexPropertyGraph<Graph, VertexProperty>
            withVertexProperty(for: VertexProperty.Type, compute: (G.VertexDescriptor, Graph) -> Sendable) → ComputedVertexPropertyGraph<Graph, VertexProperty>
            """
        }
    }

    @Test func weightedGraph() {
        assertCompletions(matching: graphMember) {
            client("graph.1️⃣")
        } matches: {
            """
            acyclicView() → DAGView<WeightedGraph<Int, UInt>>?
            acyclicView(using: TopologicalSortAlgorithm) → DAGView<WeightedGraph<Int, UInt>>?
            addEdge(from: Int, to: Int, value: UInt) → KeyedEdge<Int>
            addEdge(from: Int, to: Int, value: UInt) → KeyedEdge<Int>?
            addVertex(key: Int) → Void
            adjacentVertices(of: Int) → [Int]
            agentSchedules(for: [(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor)], using: MultiAgentPathAlgorithm) → [[IncidenceGraph.VertexDescriptor]]?
            allPaths(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor, using: AllPathsAlgorithm) → Sequence
            allPaths(from: Int, to: Int) → SimplePaths<WeightedGraph<Int, UInt>>
            allPaths(from: Int, to: Int, maxLength: Int?) → SimplePaths<WeightedGraph<Int, UInt>>
            allShortestPaths(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor, using: AllShortestPathsAlgorithm) → [GraphPath<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor>]
            allShortestPaths(from: IncidenceGraph.VertexDescriptor, until: (IncidenceGraph.VertexDescriptor) -> Bool, using: AllShortestPathsUntilAlgorithm) → [GraphPath<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor>]
            allShortestPaths(from: IncidenceGraph.VertexDescriptor, using: AllShortestPathsUntilAlgorithm & HasSearchGoal) → [GraphPath<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor>]
            allShortestPaths(from: Int, to: Int) → [GraphPath<Int, KeyedEdge<Int>>]
            allShortestPaths(from: Int, to: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → [GraphPath<Int, KeyedEdge<Int>>]
            allShortestPaths(from: Int, until: (Int) -> Bool) → [GraphPath<Int, KeyedEdge<Int>>]
            allShortestPaths(from: Int, until: (Int) -> Bool, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → [GraphPath<Int, KeyedEdge<Int>>]
            articulationPoints() → ArticulationPointsResult<Int, KeyedEdge<Int>>
            articulationPoints(using: ArticulationPointsAlgorithm) → ArticulationPointsResult<Hashable, Hashable>
            bipartiteView() → BipartiteGraphView<WeightedGraph<Int, UInt>>?
            bipartiteView(partition: (Int) -> BipartitePartition) → BipartiteGraphView<WeightedGraph<Int, UInt>>?
            bipartiteView(using: BipartitionAlgorithm) → BipartiteGraphView<WeightedGraph<Int, UInt>>?
            bipartition() → (left: [Int], right: [Int])?
            bipartition(using: BipartitionAlgorithm) → (left: [Hashable], right: [Hashable])?
            cartesianProduct(with: IncidenceGraph) → CartesianProductGraph<WeightedGraph<Int, UInt>, IncidenceGraph>
            centrality() → CentralityResult<Int>
            centrality(storingIn: &MutablePropertyMap, using: PageRankAlgorithm) → PageRankConvergence
            centrality(storingIn: &MutablePropertyMap, using: PersonalizedPageRankAlgorithm) throws → PageRankConvergence
            centrality(using: CentralityAlgorithm) → CentralityResult<Hashable>
            centrality(using: PersonalizedPageRankAlgorithm) throws → CentralityResult<Hashable>
            cliques() → CliqueDetectionResult<Int>
            cliques(using: CliqueDetectionAlgorithm) → CliqueDetectionResult<Hashable>
            coloring() → GraphColoring<Int, Int>
            coloring(storingIn: &MutablePropertyMap) → ColoringSummary // BidirectionalGraph (Graphs), IncidenceGraph (Graphs)
            coloring(storingIn: &MutablePropertyMap, using: ColoringAlgorithm) → ColoringSummary
            coloring(using: ColoringAlgorithm) → GraphColoring<Hashable, Hashable>
            communities() → CommunityDetectionResult<Int>
            communities(using: CommunityDetectionAlgorithm) → CommunityDetectionResult<Hashable>
            complement() → ComplementGraphView<WeightedGraph<Int, UInt>>
            condensation() → KeyedGraph<Int, [Int], [KeyedEdge<Int>]>
            condensation(using: StronglyConnectedComponentsAlgorithm) → KeyedGraph<Int, [Int], [KeyedEdge<Int>]>
            connectedComponents() → ConnectedComponentsResult<Int>
            connectedComponents(using: ConnectedComponentsAlgorithm) → ConnectedComponentsResult<Hashable>
            contains(edge: KeyedEdge<Int>) → Bool
            contains(vertex: Int) → Bool
            contractionHierarchy(weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → ContractionHierarchy<WeightedGraph<Int, UInt>, NonnegativeWeight>
            contractionHierarchy(weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>, vertexRank: ((Int) -> Int)?) → ContractionHierarchy<WeightedGraph<Int, UInt>, NonnegativeWeight>
            costs(cost: CostDefinition<WeightedGraph<Int, UInt>, Value>) → ComputedPropertyMap<KeyedEdge<Int>, Value>
            degree(of: Int) → Int
            description → String
            destination(of: KeyedEdge<Int>) → Int?
            diameter(using: ShortestDistancesAlgorithm) → Cost<Comparable>?
            diameter(weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → Cost<AdditiveArithmetic & Comparable>?
            distanceRows(using: ShortestDistancesAlgorithm) → Sequence<DistanceRow<KeyedGraph<Int, NoValue, UInt>.VertexDescriptor, D>>
            dominatorForest(from: Sequence) → DominatorForest<Int>?
            dominatorForest(from: Sequence, using: DominatorsAlgorithm) → DominatorForest<Hashable>?
            dominatorTree(from: Hashable, using: DominatorsAlgorithm) → DominatorTree<Hashable>?
            dominatorTree(from: Int) → DominatorTree<Int>?
            earliestArrival(from: Equatable, to: Equatable, using: EarliestArrivalAlgorithm) → (time: Comparable, path: GraphPath<Equatable, IncidenceGraph.EdgeDescriptor>)?
            eccentricities(using: ShortestDistancesAlgorithm) → Eccentricities<Int, Comparable>
            eccentricities(weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → Eccentricities<Int, AdditiveArithmetic & Comparable>
            eccentricity(of: Int, using: ShortestDistancesAlgorithm) → Cost<Comparable>?
            eccentricity(of: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → Cost<AdditiveArithmetic & Comparable>?
            edge(from: Int, to: Int) → KeyedEdge<Int>?
            edgeCount → Int
            edgeIndex() → DescriptorIndex<KeyedEdge<Int>>
            edgeMap(read: (KeyedEdge<Int>) -> Value) → ComputedPropertyMap<KeyedEdge<Int>, Value>
            edges() → [KeyedEdge<Int>]
            edges(from: Int, to: Int) → [KeyedEdge<Int>]
            edgesBreakingCycles() → [KeyedEdge<Int>]
            edgesBreakingCycles(weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → [KeyedEdge<Int>]
            encode(to: any Encoder) throws → Void
            eulerianCycle() → GraphPath<Int, KeyedEdge<Int>>?
            eulerianCycle(using: EulerianCycleAlgorithm) → GraphPath<Hashable, (BidirectionalGraph & VertexListGraph).EdgeDescriptor>?
            eulerianPath() → GraphPath<Int, KeyedEdge<Int>>?
            eulerianPath(using: EulerianPathAlgorithm) → GraphPath<Hashable, (BidirectionalGraph & VertexListGraph).EdgeDescriptor>?
            expanded(initialState: State, transition: (State, KeyedEdge<Int>) -> State?) → StateExpandedGraphView<WeightedGraph<Int, UInt>, State>
            filterEdges(where: (KeyedEdge<Int>) -> Bool) → FilteredGraphView<WeightedGraph<Int, UInt>>
            filterVertices(where: (Int) -> Bool) → FilteredGraphView<WeightedGraph<Int, UInt>>
            filtered() → FilteredGraphView<WeightedGraph<Int, UInt>>
            filtered(includeVertex: (Int) -> Bool, includeEdge: (KeyedEdge<Int>) -> Bool) → FilteredGraphView<WeightedGraph<Int, UInt>>
            findCycle() → GraphPath<Int, KeyedEdge<Int>>?
            findIsomorphism(to: WeightedGraph<Int, UInt>) → [Int : Int]?
            findIsomorphism(to: WeightedGraph<Int, UInt>, using: IsomorphismAlgorithm) → [Hashable : Hashable]?
            flowField(toward: Sequence, using: MultiSourceSearchAlgorithm) → FlowField<MultiSourceVisits<SettledSearch, MultiSourceSearchAlgorithm.Distance>>
            hamiltonianCycle() → GraphPath<Int, KeyedEdge<Int>>?
            hamiltonianCycle(using: HamiltonianCycleAlgorithm) → GraphPath<Hashable, (IncidenceGraph & VertexListGraph).EdgeDescriptor>?
            hamiltonianPath() → GraphPath<Int, KeyedEdge<Int>>?
            hamiltonianPath(from: Hashable, to: Hashable, using: HamiltonianPathAlgorithm) → GraphPath<Hashable, (IncidenceGraph & VertexListGraph).EdgeDescriptor>?
            hamiltonianPath(from: Hashable, using: HamiltonianPathAlgorithm) → GraphPath<Hashable, (IncidenceGraph & VertexListGraph).EdgeDescriptor>?
            hamiltonianPath(from: Int) → GraphPath<Int, KeyedEdge<Int>>?
            hamiltonianPath(using: HamiltonianPathAlgorithm) → GraphPath<Hashable, (IncidenceGraph & VertexListGraph).EdgeDescriptor>?
            hasEulerianCycle() → Bool
            hasEulerianCycle(using: ConnectedPropertyAlgorithm) → Bool
            hasEulerianPath() → Bool
            hasEulerianPath(using: ConnectedPropertyAlgorithm) → Bool
            hasHamiltonianCycle() → Bool
            hasHamiltonianCycle(using: HamiltonianCycleAlgorithm) → Bool
            hasHamiltonianCycle(using: HamiltonianCycleAlgorithm, diracAlgorithm: DiracPropertyAlgorithm, oreAlgorithm: OrePropertyAlgorithm) → Bool
            hasHamiltonianPath() → Bool
            hasHamiltonianPath(using: HamiltonianPathAlgorithm) → Bool
            hasHamiltonianPath(using: HamiltonianPathAlgorithm, diracAlgorithm: DiracPropertyAlgorithm, oreAlgorithm: OrePropertyAlgorithm) → Bool
            hasPath(from: Int, to: Int) → Bool
            inDegree(of: Int) → Int
            incomingEdges(of: Int) → [KeyedEdge<Int>]
            indexingIncomingEdges() → IncomingEdgeIndex<WeightedGraph<Int, UInt>>
            induced(by: Sequence) → InducedSubgraph<WeightedGraph<Int, UInt>>
            induced(byEdges: Sequence) → InducedSubgraph<SelectedEdges<WeightedGraph<Int, UInt>>>
            isBipartite() → Bool
            isBipartite(using: BipartitePropertyAlgorithm) → Bool
            isConnected() → Bool
            isConnected(using: ConnectedPropertyAlgorithm) → Bool
            isCyclic() → Bool
            isCyclic(using: CyclicPropertyAlgorithm) → Bool
            isIsolated(vertex: Int) → Bool
            isIsomorphic(to: WeightedGraph<Int, UInt>) → Bool
            isIsomorphic(to: WeightedGraph<Int, UInt>, using: IsomorphismAlgorithm) → Bool
            isLeaf(vertex: Int) → Bool
            isPlanar() → Bool
            isPlanar(using: PlanarPropertyAlgorithm) → Bool
            isSink(vertex: Int) → Bool
            isSource(vertex: Int) → Bool
            isTree() → Bool
            isTree(using: TreePropertyAlgorithm) → Bool
            kShortestPaths(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor, k: Int, using: KShortestPathsAlgorithm) → [GraphPath<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor>]
            kShortestPaths(from: Int, to: Int, k: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → [GraphPath<Int, KeyedEdge<Int>>]
            labelWeaklyConnectedComponents(storingIn: &MutablePropertyMap) → Int // BidirectionalGraph (Graphs), IncidenceGraph (Graphs)
            landmarks(count: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → LandmarkIndex<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>
            landmarks(landmarks: Sequence, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → LandmarkIndex<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>
            lexicographicProduct(with: IncidenceGraph & VertexListGraph) → LexicographicProductGraph<WeightedGraph<Int, UInt>, IncidenceGraph & VertexListGraph>
            longestPath(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor, using: LongestPathAlgorithm) → GraphPath<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor>?
            longestPath(from: Int, to: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>) → GraphPath<Int, KeyedEdge<Int>>?
            longestPath(weight: CostDefinition<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>) → GraphPath<Int, KeyedEdge<Int>>?
            makeEdgeMap(default: Value) → DictionaryPropertyMap<KeyedEdge<Int>, Value>
            makeEdgePropertyMap() → DictionaryPropertyMap<KeyedEdge<Int>, EdgePropertyValues>
            makeVertexMap(default: Value) → DictionaryPropertyMap<Int, Value>
            makeVertexPropertyMap() → DictionaryPropertyMap<Int, VertexPropertyValues>
            mapEdgeValues(transform: (UInt) throws -> NewValue) rethrows → KeyedGraph<Int, NoValue, NewValue>
            mapVertexValues(transform: (NoValue) throws -> NewValue) rethrows → KeyedGraph<Int, NewValue, UInt>
            maximalCliques() → AlgorithmResults<[Int], BronKerbosch<WeightedGraph<Int, UInt>>.Event>
            maximalCliques(using: MaximalCliqueSequenceAlgorithm) → AlgorithmResults<[Hashable], MaximalCliqueSequenceAlgorithm.Event>
            maximumFlow(from: Hashable, to: Hashable, storingEdgeFlowsIn: &MutablePropertyMap, using: MaximumFlowAlgorithm) → AdditiveArithmetic & Comparable
            maximumFlow(from: Hashable, to: Hashable, using: MaximumFlowAlgorithm) → MaximumFlowResult<Hashable, Hashable, AdditiveArithmetic & Comparable>
            maximumFlow(from: Int, to: Int, capacity: CostDefinition<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>) → MaximumFlowResult<Int, KeyedEdge<Int>, AdditiveArithmetic & Comparable>
            maximumFlow(from: Int, to: Int, capacity: CostDefinition<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>, storingEdgeFlowsIn: &MutablePropertyMap) → AdditiveArithmetic & Comparable
            maximumMatching() → GeneralMatchingResult<Int, KeyedEdge<Int>>
            maximumMatching(storingPartnersIn: &MutablePropertyMap) → Int
            maximumMatching(storingPartnersIn: &MutablePropertyMap, using: GeneralMatchingAlgorithm) → Int
            maximumMatching(using: GeneralMatchingAlgorithm) → GeneralMatchingResult<Hashable, (IncidenceGraph & VertexListGraph).EdgeDescriptor>
            memoized() → MemoizedGraph<WeightedGraph<Int, UInt>>
            memoized(capacity: Int) → MemoizedGraph<WeightedGraph<Int, UInt>>
            minimumCostFlow(from: Hashable, to: Hashable, demand: (Comparable & SignedNumeric)?, using: MinimumCostFlowAlgorithm) → MinimumCostFlowResult<Hashable, Hashable, Comparable & SignedNumeric>
            minimumCostFlow(from: Hashable, to: Hashable, using: MinimumCostFlowAlgorithm) → MinimumCostFlowResult<Hashable, Hashable, Comparable & SignedNumeric>
            minimumCostFlow(from: Int, to: Int, capacity: CostDefinition<WeightedGraph<Int, UInt>, Comparable & SignedNumeric>, unitCost: CostDefinition<WeightedGraph<Int, UInt>, Comparable & SignedNumeric>) → MinimumCostFlowResult<Int, KeyedEdge<Int>, Comparable & SignedNumeric>
            minimumCostFlow(from: Int, to: Int, capacity: CostDefinition<WeightedGraph<Int, UInt>, Comparable & SignedNumeric>, unitCost: CostDefinition<WeightedGraph<Int, UInt>, Comparable & SignedNumeric>, demand: (Comparable & SignedNumeric)?) → MinimumCostFlowResult<Int, KeyedEdge<Int>, Comparable & SignedNumeric>
            minimumCut(using: MinimumCutAlgorithm) → MinimumCutResult<Hashable, Hashable, AdditiveArithmetic & Comparable>?
            minimumCut(weight: CostDefinition<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>) → MinimumCutResult<Int, KeyedEdge<Int>, AdditiveArithmetic & Comparable>?
            minimumSpanningForest(using: MinimumSpanningForestAlgorithm) → MinimumSpanningForest<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>
            minimumSpanningForest(weight: CostDefinition<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>) → MinimumSpanningForest<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>
            minimumSpanningTree(using: MinimumSpanningTreeAlgorithm) → MinimumSpanningTree<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>?
            minimumSpanningTree(weight: CostDefinition<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>) → MinimumSpanningTree<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>?
            orderingOutgoingEdges(by: (KeyedEdge<Int>, KeyedEdge<Int>) -> Bool) → OrderedIncidences<WeightedGraph<Int, UInt>>
            outDegree(of: Int) → Int
            outgoingEdges(of: Int) → [KeyedEdge<Int>]
            paretoPaths(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor, using: ParetoRouteAlgorithm) → AlgorithmResults<ParetoRoute<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor, ParetoRouteAlgorithm.Costs>, ParetoRouteAlgorithm.Event>
            pathCount(from: Int, to: Int) → Numeric?
            pathCount(from: Int, to: Int, as: Numeric.Type) → Numeric?
            pathSolutions(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor, using: AnytimePathAlgorithm) → AlgorithmResults<PathSolution<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor, AnytimePathAlgorithm.Distance>, AnytimePathAlgorithm.Event>
            planarDrawing() → PlanarDrawing<Int>?
            planarDrawing(using: PlanarDrawingAlgorithm) → PlanarDrawing<Hashable>?
            planarEmbedding() → PlanarEmbeddingResult<Int>
            planarEmbedding(using: PlanarEmbeddingAlgorithm) → PlanarEmbeddingResult<Hashable>
            planner(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor, using: IncrementalPathAlgorithm) → IncrementalPathAlgorithm.Planner
            predecessors(of: Int) → Sequence<KeyedGraph<Int, NoValue, UInt>.VertexDescriptor>
            quotient(by: VertexPartition<Int>) → KeyedGraph<Int, [Int], [KeyedEdge<Int>]>
            quotient(by: VertexPartition<Int>, initialEdgeValue: Value, accumulate: (inout Value, KeyedEdge<Int>) -> Void) → KeyedGraph<Int, [Int], Value>
            radius(using: ShortestDistancesAlgorithm) → Cost<Comparable>?
            radius(weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → Cost<AdditiveArithmetic & Comparable>?
            reachableVertices(from: Hashable, using: TraversalAlgorithm) → Set<Hashable>
            reachableVertices(from: Int) → Set<Int>
            reachableVertices(fromAnyOf: Sequence) → Set<Int>
            reachableVertices(fromAnyOf: Sequence, using: TraversalAlgorithm) → Set<Hashable>
            readyGenerations() → AlgorithmResults<[Int], Kahn<WeightedGraph<Int, UInt>>.Event>
            remove(edge: KeyedEdge<Int>) → Void
            remove(vertex: Int) → Void
            removeEdges(from: Int, to: Int) → Void
            removeEdges(where: (KeyedEdge<Int>, UInt) throws -> Bool) rethrows → Void
            removeVertices(where: (Int) throws -> Bool) rethrows → Void
            removeVertices(where: (Int, NoValue) throws -> Bool) rethrows → Void
            retainingEdges(edges: Sequence) → SelectedEdges<WeightedGraph<Int, UInt>>
            reversed() → ReversedGraphView<WeightedGraph<Int, UInt>>
            rooted(at: Int) → IndexedRootedTree<WeightedGraph<Int, UInt>>?
            rootedForest() → IndexedRootedForest<WeightedGraph<Int, UInt>>?
            satisfiesDirac() → Bool
            satisfiesDirac(using: DiracPropertyAlgorithm) → Bool
            satisfiesOre() → Bool
            satisfiesOre(using: OrePropertyAlgorithm) → Bool
            satisfiesPlanarEdgeBound() → Bool
            satisfiesPlanarEdgeBound(assumingSimpleGraph: Bool) → Bool
            search(from: IncidenceGraph.VertexDescriptor, using: SearchAlgorithm) → Sequence
            search(from: Int) → DepthFirstSearchVisits<WeightedGraph<Int, UInt>>
            search(fromAnyOf: Sequence, using: MultiSourceSearchAlgorithm) → MultiSourceVisits<SettledSearch, MultiSourceSearchAlgorithm.Distance>
            searchForest(fromAnyOf: Sequence, using: MultiSourceSearchAlgorithm) → IndexedRootedForest<WeightedGraph<Int, UInt>>?
            searchStrategy(strategy: SearchAlgorithm) → SearchAlgorithm
            searchTree(from: Hashable, using: SearchTreeAlgorithm) → IndexedRootedTree<WeightedGraph<Int, UInt>>?
            shortestDistance(from: Equatable, to: Equatable, using: ShortestDistanceAlgorithm) → Distance?
            shortestDistance(from: IncidenceGraph.VertexDescriptor, until: (IncidenceGraph.VertexDescriptor) -> Bool, using: ShortestDistanceAlgorithm) → Distance?
            shortestDistance(from: IncidenceGraph.VertexDescriptor, using: HasSearchGoal & ShortestDistanceAlgorithm) → (HasSearchGoal & ShortestDistanceAlgorithm).Distance?
            shortestDistance(from: Int, to: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → (AdditiveArithmetic & Comparable)?
            shortestDistance(from: Int, until: (Int) -> Bool, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → (AdditiveArithmetic & Comparable)?
            shortestDistance(fromAnyOf: Sequence, to: Hashable, using: MultiSourceSearchAlgorithm) → MultiSourceSearchAlgorithm.Distance?
            shortestDistance(fromAnyOf: Sequence, to: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → (AdditiveArithmetic & Comparable)?
            shortestDistance(fromAnyOf: Sequence, until: (Hashable) -> Bool, using: MultiSourceSearchAlgorithm) → MultiSourceSearchAlgorithm.Distance?
            shortestDistance(fromAnyOf: Sequence, until: (Int) -> Bool, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → (AdditiveArithmetic & Comparable)?
            shortestDistances(from: Hashable, using: ShortestDistancesAlgorithm) → [Hashable : Distance]
            shortestDistances(from: IncidenceGraph.VertexDescriptor, storingIn: &MutablePropertyMap, using: ShortestDistancesAlgorithm) → Bool
            shortestDistances(from: IncidenceGraph.VertexDescriptor, storingIn: MutablePropertyMap, using: ShortestDistancesAlgorithm) → MutablePropertyMap
            shortestDistances(from: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → [Int : AdditiveArithmetic & Comparable]
            shortestDistances(fromAnyOf: Sequence, storingIn: &MutablePropertyMap, using: MultiSourceSearchAlgorithm) → Bool
            shortestDistances(fromAnyOf: Sequence, storingIn: &MutablePropertyMap, using: MultiSourceSearchAlgorithm) → Void
            shortestDistances(fromAnyOf: Sequence, storingIn: MutablePropertyMap, using: MultiSourceSearchAlgorithm) → MutablePropertyMap
            shortestDistances(fromAnyOf: Sequence, using: MultiSourceSearchAlgorithm) → [Hashable : MultiSourceSearchAlgorithm.Distance]
            shortestDistances(fromAnyOf: Sequence, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → [Int : AdditiveArithmetic & Comparable]
            shortestPath(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor, using: ShortestPathAlgorithm) → GraphPath<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor>?
            shortestPath(from: IncidenceGraph.VertexDescriptor, until: (IncidenceGraph.VertexDescriptor) -> Bool, using: ShortestPathUntilAlgorithm) → GraphPath<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor>?
            shortestPath(from: IncidenceGraph.VertexDescriptor, using: HasSearchGoal & ShortestPathUntilAlgorithm) → GraphPath<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor>?
            shortestPath(from: Int, to: Int) → GraphPath<Int, KeyedEdge<Int>>?
            shortestPath(from: Int, to: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → GraphPath<Int, KeyedEdge<Int>>?
            shortestPath(from: Int, until: (Int) -> Bool) → GraphPath<Int, KeyedEdge<Int>>?
            shortestPath(from: Int, until: (Int) -> Bool, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → GraphPath<Int, KeyedEdge<Int>>?
            shortestPath(fromAnyOf: Sequence, to: Hashable, using: MultiSourceSearchAlgorithm) → GraphPath<Hashable, IncidenceGraph.EdgeDescriptor>?
            shortestPath(fromAnyOf: Sequence, to: Int) → GraphPath<Int, KeyedEdge<Int>>?
            shortestPath(fromAnyOf: Sequence, to: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → GraphPath<Int, KeyedEdge<Int>>?
            shortestPath(fromAnyOf: Sequence, until: (Hashable) -> Bool, using: MultiSourceSearchAlgorithm) → GraphPath<Hashable, IncidenceGraph.EdgeDescriptor>?
            shortestPath(fromAnyOf: Sequence, until: (Int) -> Bool) → GraphPath<Int, KeyedEdge<Int>>?
            shortestPath(fromAnyOf: Sequence, until: (Int) -> Bool, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → GraphPath<Int, KeyedEdge<Int>>?
            shortestPathCount(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor, as: Numeric.Type, using: ShortestPathCountAlgorithm) → Numeric?
            shortestPathCount(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor, using: ShortestPathCountAlgorithm) → Numeric?
            shortestPathCount(from: Int, to: Int) → Numeric?
            shortestPathCount(from: Int, to: Int, as: Numeric.Type) → Numeric?
            shortestPathRows(using: SingleSourceShortestPathAlgorithm) → Sequence<SingleSourceShortestPaths<WeightedGraph<Int, UInt>.VertexDescriptor, WeightedGraph<Int, UInt>.EdgeDescriptor, AdditiveArithmetic & Comparable>>
            shortestPathSequence(from: IncidenceGraph.VertexDescriptor, to: IncidenceGraph.VertexDescriptor, using: ShortestPathSequenceAlgorithm) → AlgorithmResults<GraphPath<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor>, ShortestPathSequenceAlgorithm.Event>
            shortestPathSequence(from: Int, to: Int) → AlgorithmResults<GraphPath<Int, KeyedEdge<Int>>, BreadthFirstSearch<WeightedGraph<Int, UInt>>.Event>
            shortestPathSequence(from: Int, to: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → AlgorithmResults<GraphPath<Int, KeyedEdge<Int>>, BacktrackingDijkstra<WeightedGraph<Int, UInt>, NonnegativeWeight>.Event>
            shortestPaths(from: Hashable, using: SingleSourceAllShortestPathsAlgorithm) → ShortestPathsWithAllPredecessors<Hashable, (IncidenceGraph & VertexListGraph).EdgeDescriptor, AdditiveArithmetic & Comparable>
            shortestPaths(from: Hashable, using: SingleSourceShortestPathAlgorithm) → SingleSourceShortestPaths<Hashable, (IncidenceGraph & VertexListGraph).EdgeDescriptor, AdditiveArithmetic & Comparable>
            shortestPaths(from: Int) → SingleSourceShortestPaths<Int, KeyedEdge<Int>, Int>
            shortestPaths(from: Int, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → SingleSourceShortestPaths<Int, KeyedEdge<Int>, AdditiveArithmetic & Comparable>
            shortestPathsForAllPairs(using: ShortestPathsForAllPairsAlgorithm) → AllPairsShortestPaths<Hashable, (IncidenceGraph & VertexListGraph).EdgeDescriptor, AdditiveArithmetic & Comparable>
            shortestPathsForAllPairs(weight: CostDefinition<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>) → AllPairsShortestPaths<Int, KeyedEdge<Int>, AdditiveArithmetic & Comparable>
            shortestRoute(from: Hashable, to: Hashable?, visiting: Sequence, using: StopRouteAlgorithm) → StopRoute<Hashable, IncidenceGraph.EdgeDescriptor, AdditiveArithmetic & Comparable>?
            shortestRoute(from: Hashable, visiting: Sequence, using: StopRouteAlgorithm) → StopRoute<Hashable, IncidenceGraph.EdgeDescriptor, AdditiveArithmetic & Comparable>?
            shortestRoute(from: Int, to: Int?, visiting: Sequence) → StopRoute<Int, KeyedEdge<Int>, Int>?
            shortestRoute(from: Int, to: Int?, visiting: Sequence, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → StopRoute<Int, KeyedEdge<Int>, AdditiveArithmetic & Comparable>?
            shortestRoute(from: Int, visiting: Sequence) → StopRoute<Int, KeyedEdge<Int>, Int>?
            shortestRoute(from: Int, visiting: Sequence, weight: CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>) → StopRoute<Int, KeyedEdge<Int>, AdditiveArithmetic & Comparable>?
            snapshot() → IncidenceSnapshot<Int, KeyedEdge<Int>>
            snapshot(reachableFrom: Sequence) → IncidenceSnapshot<Int, KeyedEdge<Int>>
            source(of: KeyedEdge<Int>) → Int?
            spanningTreeEdges(using: SpanningTreeEdgesAlgorithm) → AlgorithmResults<IncidenceGraph.EdgeDescriptor, SpanningTreeEdgesAlgorithm.Event>
            storedValue(of: Int) → NoValue
            strongComponentSequence() → AlgorithmResults<[Int], TarjanStronglyConnectedComponents<WeightedGraph<Int, UInt>>.Event>
            strongProduct(with: IncidenceGraph) → StrongProductGraph<WeightedGraph<Int, UInt>, IncidenceGraph>
            stronglyConnectedComponents() → StronglyConnectedComponentsResult<Int>
            stronglyConnectedComponents(using: StronglyConnectedComponentsAlgorithm) → StronglyConnectedComponentsResult<Hashable>
            successors(of: Int) → Sequence<KeyedGraph<Int, NoValue, UInt>.VertexDescriptor>
            tensorProduct(with: IncidenceGraph) → TensorProductGraph<WeightedGraph<Int, UInt>, IncidenceGraph>
            topologicalGenerations() → [[Int]]?
            topologicalGenerations(using: TopologicalSortAlgorithm) → [[Int]]?
            topologicalSort() → TopologicalSortResult<Int>
            topologicalSort(using: TopologicalSortAlgorithm) → TopologicalSortResult<Hashable>
            transitiveReduction() → FilteredGraphView<WeightedGraph<Int, UInt>>?
            transitiveReduction(using: TopologicalSortAlgorithm) → FilteredGraphView<WeightedGraph<Int, UInt>>?
            traverse(from: IncidenceGraph.VertexDescriptor, using: TraversalAlgorithm) → TraversalResult<IncidenceGraph.VertexDescriptor, IncidenceGraph.EdgeDescriptor>
            traverse(from: Int) → TraversalResult<Int, KeyedEdge<Int>>
            undirected() → UndirectedGraphView<WeightedGraph<Int, UInt>>
            unweightedDistance(from: Int, to: Int) → Int?
            unweightedDistance(from: Int, to: Int, storingIn: &MutablePropertyMap) → Int?
            unweightedDistance(from: Int, to: Int, storingIn: MutablePropertyMap) → Int?
            unweightedDistance(fromAnyOf: Sequence, to: Int) → Int?
            unweightedDistance(fromAnyOf: Sequence, to: Int, storingIn: &MutablePropertyMap) → Int?
            unweightedDistance(fromAnyOf: Sequence, to: Int, storingIn: MutablePropertyMap) → Int?
            unweightedDistances(from: Int) → [Int : Int]
            unweightedDistances(from: Int, storingIn: &MutablePropertyMap) → Void
            unweightedDistances(from: Int, storingIn: MutablePropertyMap) → MutablePropertyMap
            unweightedDistances(fromAnyOf: Sequence) → [Int : Int]
            unweightedDistances(fromAnyOf: Sequence, storingIn: &MutablePropertyMap) → Void
            unweightedDistances(fromAnyOf: Sequence, storingIn: MutablePropertyMap) → MutablePropertyMap
            updateFirstEdge(from: Int, to: Int, value: UInt) → KeyedEdge<Int>?
            verifyBipartition(left: Sequence, right: Sequence) throws → Void
            verifyOddCycle(vertices: [Int]) throws → Void
            vertexCount → Int
            vertexIndex() → DescriptorIndex<Int>
            vertexMap(read: (Int) -> Value) → ComputedPropertyMap<Int, Value>
            vertexOrder() → VertexOrdering<Int>
            vertexOrder(using: VertexOrderingAlgorithm) → VertexOrdering<Hashable>
            vertices() → UniqueElements<Int>
            weakComponentSequence() → AlgorithmResults<[Int], DepthFirstConnectedComponents<WeightedGraph<Int, UInt>>.Event>
            weakNeighborIndex() → [Int : UniqueElements<Int>]
            weakNeighbors(of: Int) → UniqueElements<Int>
            withEdgeProperty(compute: (KeyedEdge<Int>, WeightedGraph<Int, UInt>) -> Sendable) → ComputedEdgePropertyGraph<WeightedGraph<Int, UInt>, EdgeProperty>
            withEdgeProperty(for: EdgeProperty.Type, compute: (KeyedEdge<Int>, WeightedGraph<Int, UInt>) -> Sendable) → ComputedEdgePropertyGraph<WeightedGraph<Int, UInt>, EdgeProperty>
            withTaskCancellation(body: (CancellableGraphView<WeightedGraph<Int, UInt>>) throws -> Result) throws → Result
            withVertexProperty(compute: (Int, WeightedGraph<Int, UInt>) -> Sendable) → ComputedVertexPropertyGraph<WeightedGraph<Int, UInt>, VertexProperty>
            withVertexProperty(for: VertexProperty.Type, compute: (Int, WeightedGraph<Int, UInt>) -> Sendable) → ComputedVertexPropertyGraph<WeightedGraph<Int, UInt>, VertexProperty>
            """
        }
    }

    @Test func multiSourceSearch() {
        assertCompletions(matching: \.isStaticMethod) {
            client("graph.search(fromAnyOf: [0, 1], using: .1️⃣)")
        } matches: {
            """
            aStar(heuristic: Heuristic<EdgeValuedGraph & IncidenceGraph, AdditiveArithmetic & Comparable>) → MultiSourceSearchAlgorithm
            aStar(heuristic: Heuristic<EdgeValuedGraph & IncidenceGraph, AdditiveArithmetic>, calculateTotalCost: (AdditiveArithmetic & Comparable, AdditiveArithmetic) -> Comparable) → MultiSourceSearchAlgorithm
            aStar(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>, heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic & Comparable>) → MultiSourceSearchAlgorithm
            aStar(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>, heuristic: Heuristic<IncidenceGraph, AdditiveArithmetic>, calculateTotalCost: (AdditiveArithmetic & Comparable, AdditiveArithmetic) -> Comparable) → MultiSourceSearchAlgorithm
            bellmanFord() → MultiSourceSearchAlgorithm
            bellmanFord(weight: CostDefinition<EdgeListGraph & IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → MultiSourceSearchAlgorithm
            bfs() → MultiSourceSearchAlgorithm // SearchAlgorithm (Graphs), ShortestDistancesAlgorithm (Graphs)
            breadthFirst() → MultiSourceSearchAlgorithm // SearchAlgorithm (Graphs), ShortestDistancesAlgorithm (Graphs)
            dag() → MultiSourceSearchAlgorithm
            dag(weight: CostDefinition<TopologicallyOrderedGraph, AdditiveArithmetic & Comparable>) → MultiSourceSearchAlgorithm
            depthFirst() → MultiSourceSearchAlgorithm
            depthFirst(order: DepthFirstOrder<IncidenceGraph>) → MultiSourceSearchAlgorithm
            dfs() → MultiSourceSearchAlgorithm
            dfs(order: DepthFirstOrder<IncidenceGraph>) → MultiSourceSearchAlgorithm
            dial(maximumEdgeWeight: Int) → MultiSourceSearchAlgorithm // SearchAlgorithm (Graphs), ShortestDistancesAlgorithm (Graphs)
            dial(maximumEdgeWeight: Int, weight: CostDefinition<IncidenceGraph, Int>) → MultiSourceSearchAlgorithm // SearchAlgorithm (Graphs), ShortestDistancesAlgorithm (Graphs)
            dijkstra() → MultiSourceSearchAlgorithm // SearchAlgorithm (Graphs), ShortestDistancesAlgorithm (Graphs)
            dijkstra(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → MultiSourceSearchAlgorithm // SearchAlgorithm (Graphs), ShortestDistancesAlgorithm (Graphs)
            iterativelyDeepeningDFS() → MultiSourceSearchAlgorithm
            iterativelyDeepeningDFS(maxDepth: Int?) → MultiSourceSearchAlgorithm
            spfa() → MultiSourceSearchAlgorithm
            spfa(weight: CostDefinition<IncidenceGraph & VertexListGraph, AdditiveArithmetic & Comparable>) → MultiSourceSearchAlgorithm
            uniformCostSearch() → MultiSourceSearchAlgorithm // SearchAlgorithm (Graphs), ShortestDistancesAlgorithm (Graphs)
            uniformCostSearch(weight: CostDefinition<IncidenceGraph, NonnegativeWeight>) → MultiSourceSearchAlgorithm // SearchAlgorithm (Graphs), ShortestDistancesAlgorithm (Graphs)
            zeroOneBFS() → MultiSourceSearchAlgorithm // SearchAlgorithm (Graphs), ShortestDistancesAlgorithm (Graphs)
            zeroOneBFS(weight: CostDefinition<IncidenceGraph, Int>) → MultiSourceSearchAlgorithm // SearchAlgorithm (Graphs), ShortestDistancesAlgorithm (Graphs)
            """
        }
    }

    @Test func generalMatching() {
        assertCompletions(matching: \.isStaticMethod) {
            client("graph.maximumMatching(using: .1️⃣)")
        } matches: {
            """
            blossom() → GeneralMatchingAlgorithm
            """
        }
    }

    @Test func bipartiteViewOffersEachReaderAndEventOnce() throws {
        func suggestions(_ strategy: String, named name: String) throws -> [String] {
            let code = """
                func match(_ offers: WeightedGraph<Int, UInt>) {
                    guard let shifts = offers.bipartiteView() else { return }
                    _ = shifts.maximumMatching(using: \(strategy))
                }
                """
            return try completions(in: code).filter { $0.module == "Graphs" && $0.baseName == name }.map(\.name).sorted()
        }

        for objective in ["minimizing", "maximizing"] {
            #expect(try suggestions(".hungarian(\(objective): .1️⃣)", named: "value") == ["value", "value(:)"])
        }
        #expect(try suggestions(".hopcroftKarp().observing(.1️⃣) { _ in }", named: "vertexExamined") == ["vertexExamined"])
    }

    @Test func bipartiteMatching() {
        assertCompletions(matching: \.isStaticMethod) {
            "func test(_ graph: BipartiteAdjacencyList) { _ = graph.maximumMatching(using: .1️⃣) }"
        } matches: {
            """
            blossom() → GeneralMatchingAlgorithm
            hopcroftKarp() → MatchingAlgorithm
            hungarian(maximizing: CostDefinition<BipartiteGraph & IncidenceGraph & VertexListGraph, Comparable & Numeric>) → MatchingAlgorithm
            hungarian(minimizing: CostDefinition<BipartiteGraph & IncidenceGraph & VertexListGraph, Comparable & Numeric>) → MatchingAlgorithm
            """
        }
    }

    @Test func dijkstraWeight() {
        assertCompletions(matching: graphMember) {
            client("graph.shortestPath(from: 0, to: 1, using: .dijkstra(weight: .1️⃣))")
        } matches: {
            """
            edge(cost: (KeyedEdge<Int>) -> NonnegativeWeight) → CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>
            init(costToExplore: (KeyedEdge<Int>, WeightedGraph<Int, UInt>) -> NonnegativeWeight) → CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>
            map(costs: PropertyMap) → CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>
            map(costs: [KeyedEdge<Int> : NonnegativeWeight], default: NonnegativeWeight) → CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>
            nonnegative(cost: CostDefinition<WeightedGraph<Int, UInt>, AdditiveArithmetic & Comparable>) → CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>
            nonnegativeEdge(extract: (KeyedEdge<Int>) -> AdditiveArithmetic & Comparable) → CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>
            nonnegativeValue(extract: (UInt) -> AdditiveArithmetic & Comparable) → CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>
            uniform(value: NonnegativeWeight) → CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>
            unit → CostDefinition<WeightedGraph<Int, UInt>, UInt>
            value → CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>
            value(extract: (UInt) -> NonnegativeWeight) → CostDefinition<WeightedGraph<Int, UInt>, NonnegativeWeight>
            """
        }
    }

    @Test func gridHeuristic() {
        assertCompletions(matching: \.isStaticMethod) {
            """
            func test(_ graph: GridGraph, _ source: GridGraph.Vertex, _ goal: GridGraph.Vertex) {
                _ = graph.shortestPath(from: source, to: goal, using: .aStar(weight: .unit, heuristic: .1️⃣))
            }
            """
        } matches: {
            """
            distance(to: GridGraph.Vertex, using: DistanceAlgorithm<GridGraph.Vertex, AdditiveArithmetic>) → Heuristic<GridGraph, AdditiveArithmetic>
            distance(to: GridGraph.Vertex, using: DistanceAlgorithm<GridGraph.Vertex, UInt>) → Heuristic<GridGraph, UInt>
            manhattanDistance(to: GridGraph.Vertex) → Heuristic<GridGraph, UInt>
            uniform(value: AdditiveArithmetic) → Heuristic<GridGraph, AdditiveArithmetic>
            uniform(value: UInt) → Heuristic<GridGraph, UInt>
            """
        }
    }

    @Test func depthFirstOrder() {
        assertCompletions(matching: graphMember) {
            client("graph.traverse(from: 0, using: .dfs(order: .1️⃣))")
        } matches: {
            """
            init(makeObservation: (WeightedGraph<Int, UInt>, @escaping (Int) -> Void) -> AlgorithmObservation<DepthFirstSearch<WeightedGraph<Int, UInt>>.Event>) → DepthFirstOrder<WeightedGraph<Int, UInt>>
            postorder → DepthFirstOrder<WeightedGraph<Int, UInt>>
            preorder → DepthFirstOrder<WeightedGraph<Int, UInt>>
            """
        }
    }

    @Test func breadthFirstStrategy() {
        assertCompletions(matching: graphMember) {
            client("graph.traverse(from: 0, using: .bfs().1️⃣)")
        } matches: {
            """
            allowing(predicate: (BreadthFirstSearch<Graph>.Graph.VertexDescriptor, BreadthFirstSearch<Graph>.Graph.VertexDescriptor) -> Bool) → BreadthFirstSearch<Graph>
            allowingTraversal(predicate: (BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool) → ContextualBreadthFirstSearch<Graph>
            allowingTraversal(predicate: (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) → BreadthFirstSearch<Graph>
            disallowing(predicate: (BreadthFirstSearch<Graph>.Graph.VertexDescriptor, BreadthFirstSearch<Graph>.Graph.VertexDescriptor) -> Bool) → BreadthFirstSearch<Graph>
            excluding(vertices: Set<BreadthFirstSearch<Graph>.Graph.VertexDescriptor>) → BreadthFirstSearch<Graph>
            observing(eventCase: AlgorithmEventCase<BreadthFirstSearch<Graph>.Event, Payload>, receivePayload: (Payload) -> Void) → ObservedAlgorithm<BreadthFirstSearch<Graph>>
            observing(eventCase: AlgorithmEventCase<BreadthFirstSearch<Graph>.Event, Void>, receiveEvent: () -> Void) → ObservedAlgorithm<BreadthFirstSearch<Graph>>
            observing(observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>) → ObservedAlgorithm<BreadthFirstSearch<Graph>>
            observing(receiveEvent: (BreadthFirstSearch<Graph>.Event) -> Void) → ObservedAlgorithm<BreadthFirstSearch<Graph>>
            recordingAllPredecessors() → AllPredecessors<Graph, BreadthFirstSearch<Graph>.Event>
            search(from: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, in: BreadthFirstSearch<Graph>.Graph) → BreadthFirstSearch<Graph>.SearchSequence
            search(from: Graph.VertexDescriptor, in: Graph, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → BreadthFirstSearchVisits<Graph>
            search(fromAnyOf: [Graph.VertexDescriptor], in: Graph, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → MultiSourceVisits<BreadthFirstSearchVisits<Graph>, Int>
            shortestDistance(from: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, until: (BreadthFirstSearch<Graph>.Graph.VertexDescriptor) -> Bool, in: BreadthFirstSearch<Graph>.Graph, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → BreadthFirstSearch<Graph>.Distance? // ShortestDistanceAlgorithm (Graphs)
            shortestDistance(from:until:in:observation:) → (Graph.VertexDescriptor, (Graph.VertexDescriptor) -> Bool, Graph, AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) -> Int? // BreadthFirstSearch (Graphs)
            shortestDistances(from: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, in: BreadthFirstSearch<Graph>.Graph, storingIn: &MutablePropertyMap) → Bool
            shortestDistances(from: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, in: BreadthFirstSearch<Graph>.Graph, storingIn: &MutablePropertyMap, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → Bool // ShortestDistancesAlgorithm (Graphs)
            shortestDistances(from: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, in: BreadthFirstSearch<Graph>.Graph, storingIn: MutablePropertyMap) → MutablePropertyMap
            shortestDistances(from: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, in: BreadthFirstSearch<Graph>.Graph, storingIn: MutablePropertyMap, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → MutablePropertyMap // ShortestDistancesAlgorithm (Graphs)
            shortestDistances(from: Graph.VertexDescriptor, in: Graph, storingIn: &MutablePropertyMap, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → Bool // BreadthFirstSearch (Graphs)
            shortestDistances(from: Graph.VertexDescriptor, in: Graph, storingIn: MutablePropertyMap, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → MutablePropertyMap // BreadthFirstSearch (Graphs)
            shortestPath(from: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, to: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, in: BreadthFirstSearch<Graph>.Graph) → GraphPath<BreadthFirstSearch<Graph>.Graph.VertexDescriptor, BreadthFirstSearch<Graph>.Graph.EdgeDescriptor>?
            shortestPath(from: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, to: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, in: BreadthFirstSearch<Graph>.Graph, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → GraphPath<BreadthFirstSearch<Graph>.Graph.VertexDescriptor, BreadthFirstSearch<Graph>.Graph.EdgeDescriptor>? // ShortestPathAlgorithm (Graphs), ShortestPathUntilAlgorithm (Graphs)
            shortestPath(from: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, until: (BreadthFirstSearch<Graph>.Graph.VertexDescriptor) -> Bool, in: BreadthFirstSearch<Graph>.Graph) → GraphPath<BreadthFirstSearch<Graph>.Graph.VertexDescriptor, BreadthFirstSearch<Graph>.Graph.EdgeDescriptor>?
            shortestPath(from: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, until: (BreadthFirstSearch<Graph>.Graph.VertexDescriptor) -> Bool, in: BreadthFirstSearch<Graph>.Graph, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → GraphPath<BreadthFirstSearch<Graph>.Graph.VertexDescriptor, BreadthFirstSearch<Graph>.Graph.EdgeDescriptor>? // ShortestPathUntilAlgorithm (Graphs)
            shortestPath(from: Graph.VertexDescriptor, until: (Graph.VertexDescriptor) -> Bool, in: Graph, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? // BreadthFirstSearch (Graphs)
            shortestPathCount(from: Graph.VertexDescriptor, to: Graph.VertexDescriptor, as: Numeric.Type, in: Graph, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → Numeric?
            shortestPaths(from: Graph.VertexDescriptor, in: Graph, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Int>
            stoppingAfterDiscovering(limit: Int) → BreadthFirstSearch<Graph>
            stoppingAfterExpanding(limit: Int) → BreadthFirstSearch<Graph>
            traversal() → SearchTraversal<BreadthFirstSearch<Graph>>
            traversal(edges: TraversalEdges) → SearchTraversal<BreadthFirstSearch<Graph>>
            traverse(from: BreadthFirstSearch<Graph>.Graph.VertexDescriptor, in: BreadthFirstSearch<Graph>.Graph) → TraversalResult<BreadthFirstSearch<Graph>.Graph.VertexDescriptor, BreadthFirstSearch<Graph>.Graph.EdgeDescriptor>
            traverse(from: Graph.VertexDescriptor, in: Graph, observation: AlgorithmObservation<BreadthFirstSearch<Graph>.Event>?) → TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor>
            until(isGoal: (BreadthFirstSearch<Graph>.Graph.VertexDescriptor) -> Bool) → WithGoal<BreadthFirstSearch<Graph>, BreadthFirstSearch<Graph>.Graph> // ShortestDistanceAlgorithm (Graphs), ShortestPathUntilAlgorithm (Graphs)
            withinHops(maximum: Int) → BreadthFirstSearch<Graph>
            """
        }
    }

    @Test func searchSequence() {
        assertCompletions(matching: graphMember) {
            client("graph.search(from: 0, using: .dijkstra(weight: .value)).1️⃣")
        } matches: {
            """
            compactMap(values: PropertyMap) → [Value]
            configuring(update: (DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>) -> DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>) → ObservedAlgorithm<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>>
            filter(included: any PropertyMap<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Visit, Bool>) → [DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Visit]
            grouped(by: PropertyMap) → [Hashable : [DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Visit]]
            makeIterator() → ObservedAlgorithm<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>>.Iterator
            makeIterator(observation: AlgorithmObservation<ObservedAlgorithm<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>>.Event>?) → ObservedAlgorithm<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>>.Iterator
            map(values: PropertyMap) → [Value]
            max(by: any PropertyMap<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Visit, Comparable>) → DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Visit?
            min(by: any PropertyMap<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Visit, Comparable>) → DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Visit?
            observing(eventCase: AlgorithmEventCase<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Event, Payload>, receivePayload: (Payload) -> Void) → ObservedAlgorithm<ObservedAlgorithm<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>>>
            observing(eventCase: AlgorithmEventCase<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Event, Void>, receiveEvent: () -> Void) → ObservedAlgorithm<ObservedAlgorithm<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>>>
            observing(observation: AlgorithmObservation<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Event>) → ObservedAlgorithm<ObservedAlgorithm<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>>>
            observing(receiveEvent: (DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Event) -> Void) → ObservedAlgorithm<ObservedAlgorithm<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>>>
            searchedGraph → KeyedGraph<Int, NoValue, UInt>
            settledPaths() → SettledPaths<ObservedAlgorithm<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>>>
            sorted(by: PropertyMap) → [DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Visit]
            sum(of: PropertyMap) → AdditiveArithmetic
            withObservation(later: AlgorithmObservation<ObservedAlgorithm<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>>.Event>?, run: (DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>, AlgorithmObservation<ObservedAlgorithm<DijkstraVisits<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>>.Event>) throws -> Result) rethrows → Result
            """
        }
    }

    @Test func shortestPath() {
        assertCompletions(matching: graphMember) {
            client("graph.shortestPath(from: 0, to: 1, using: .dijkstra(weight: .value))?.1️⃣")
        } matches: {
            """
            description → String
            destination → KeyedGraph<Int, NoValue, UInt>.VertexDescriptor
            edges → [KeyedGraph<Int, NoValue, UInt>.EdgeDescriptor]
            hash(into: &Hasher) → Void
            hashValue → Int
            source → KeyedGraph<Int, NoValue, UInt>.VertexDescriptor
            steps → Sequence<(source: KeyedGraph<Int, NoValue, UInt>.VertexDescriptor, edge: KeyedGraph<Int, NoValue, UInt>.EdgeDescriptor, destination: KeyedGraph<Int, NoValue, UInt>.VertexDescriptor)>
            total(using: PropertyMap) → AdditiveArithmetic
            vertices → [KeyedGraph<Int, NoValue, UInt>.VertexDescriptor]
            """
        }
    }

    @Test func singleSourceShortestPaths() {
        assertCompletions(matching: graphMember) {
            client("graph.shortestPaths(from: 0, using: .dijkstra(weight: .value)).1️⃣")
        } matches: {
            """
            bound(to: IncidenceGraph) → BoundPaths<IncidenceGraph, Dijkstra<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Weight>
            closestVertex(where: (KeyedGraph<Int, NoValue, UInt>.VertexDescriptor) -> Bool) → KeyedGraph<Int, NoValue, UInt>.VertexDescriptor?
            description → String
            distance(to: KeyedGraph<Int, NoValue, UInt>.VertexDescriptor) → Cost<Dijkstra<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Weight>?
            distanceMap → SavedPathMap<KeyedGraph<Int, NoValue, UInt>.VertexDescriptor, Cost<Dijkstra<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Weight>>
            distances → [KeyedGraph<Int, NoValue, UInt>.VertexDescriptor : Cost<Dijkstra<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Weight>]
            hasNegativeCycle → Bool
            hasPath(to: KeyedGraph<Int, NoValue, UInt>.VertexDescriptor) → Bool
            isComplete → Bool
            path(from: KeyedGraph<Int, NoValue, UInt>.VertexDescriptor, to: KeyedGraph<Int, NoValue, UInt>.VertexDescriptor, in: IncidenceGraph) → GraphPath<KeyedGraph<Int, NoValue, UInt>.VertexDescriptor, KeyedGraph<Int, NoValue, UInt>.EdgeDescriptor>?
            path(to: KeyedGraph<Int, NoValue, UInt>.VertexDescriptor, in: IncidenceGraph) → GraphPath<KeyedGraph<Int, NoValue, UInt>.VertexDescriptor, KeyedGraph<Int, NoValue, UInt>.EdgeDescriptor>?
            predecessorMap → SavedPathMap<KeyedGraph<Int, NoValue, UInt>.VertexDescriptor, KeyedGraph<Int, NoValue, UInt>.EdgeDescriptor>
            predecessors → [KeyedGraph<Int, NoValue, UInt>.VertexDescriptor : KeyedGraph<Int, NoValue, UInt>.EdgeDescriptor?]
            shortestDistance(where: (KeyedGraph<Int, NoValue, UInt>.VertexDescriptor) -> Bool) → Dijkstra<WeightedGraph<Int, UInt>, KeyedGraph<Int, NoValue, UInt>.Payload>.Weight?
            shortestPath(where: (KeyedGraph<Int, NoValue, UInt>.VertexDescriptor) -> Bool, in: IncidenceGraph) → GraphPath<KeyedGraph<Int, NoValue, UInt>.VertexDescriptor, KeyedGraph<Int, NoValue, UInt>.EdgeDescriptor>?
            source → KeyedGraph<Int, NoValue, UInt>.VertexDescriptor?
            status → ShortestPathStatus
            """
        }
    }
}
