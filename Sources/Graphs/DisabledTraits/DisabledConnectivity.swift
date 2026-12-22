#if GRAPHS_USES_TRAITS && !GRAPHS_CONNECTIVITY
    // MARK: - Strategies

    extension DisabledAlgorithm: DominatorsAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func dominatorForest(
            from entries: some Sequence<Graph.VertexDescriptor>,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> DominatorForest<Graph.VertexDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension DominatorsAlgorithm {
        public static func iterative<G>() -> Self where Self == DisabledAlgorithm<G, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable {
        public func dominatorForest(from entries: some Sequence<VertexDescriptor>) -> DominatorForest<VertexDescriptor>? { disabledTrait() }
        public func dominatorTree(from entry: VertexDescriptor) -> DominatorTree<VertexDescriptor>? { disabledTrait() }
    }

    extension DisabledAlgorithm: ConnectedComponentsAlgorithm, StronglyConnectedComponentsAlgorithm, TopologicalSortAlgorithm
    where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func connectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> ConnectedComponentsResult<Graph.VertexDescriptor> { disabledTrait() }

        public func stronglyConnectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> StronglyConnectedComponentsResult<Graph.VertexDescriptor> { disabledTrait() }

        public func topologicalSort(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> TopologicalSortResult<Graph.VertexDescriptor> { disabledTrait() }
    }

    extension DisabledAlgorithm: ArticulationPointsAlgorithm
    where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
        public func articulationPoints(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> ArticulationPointsResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension ConnectedComponentsAlgorithm {
        public static func dfs<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func unionFind<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension StronglyConnectedComponentsAlgorithm {
        public static func kosaraju<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func tarjan<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension TopologicalSortAlgorithm {
        public static func dfs<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func kahn<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension ArticulationPointsAlgorithm {
        public static func tarjan<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    // MARK: - Graphs

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        public func weakComponentSequence() -> AlgorithmResults<[VertexDescriptor], Never> { disabledTrait() }
        public func strongComponentSequence() -> AlgorithmResults<[VertexDescriptor], Never> { disabledTrait() }
        public func readyGenerations() -> AlgorithmResults<[VertexDescriptor], Never> { disabledTrait() }
        public func connectedComponents() -> ConnectedComponentsResult<VertexDescriptor> { disabledTrait() }
        public func acyclicView() -> DAGView<Self>? { disabledTrait() }
        public func topologicalSort() -> TopologicalSortResult<VertexDescriptor> { disabledTrait() }
        public func topologicalGenerations(using algorithm: some TopologicalSortAlgorithm<Self>) -> [[VertexDescriptor]]? { disabledTrait() }
        public func topologicalGenerations() -> [[VertexDescriptor]]? { disabledTrait() }
        public func findCycle() -> Path<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
        public func condensation(
            using algorithm: some StronglyConnectedComponentsAlgorithm<Self>
        ) -> KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]> { disabledTrait() }
        public func condensation() -> KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]> { disabledTrait() }
        public func longestPath<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> Path<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable & Sendable {
        // The placeholders never wait, but callers write `await`.
        // swiftlint:disable async_without_await
        public func runInTopologicalOrder<Output: Sendable>(
            maxConcurrentTasks: Int = .max,
            operation: @escaping @Sendable (VertexDescriptor, [VertexDescriptor: Output]) async throws -> Output
        ) async throws -> [VertexDescriptor: Output] { disabledTrait() }
        public func runInTopologicalOrder(
            maxConcurrentTasks: Int = .max,
            operation: @escaping @Sendable (VertexDescriptor) async throws -> Void
        ) async throws { disabledTrait() }
        // swiftlint:enable async_without_await
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        public func articulationPoints() -> ArticulationPointsResult<VertexDescriptor, EdgeDescriptor> { disabledTrait() }
        public func transitiveReduction(using algorithm: some TopologicalSortAlgorithm<Self>) -> FilteredGraphView<Self>? { disabledTrait() }
        public func transitiveReduction() -> FilteredGraphView<Self>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable {
        public func longestPath<Weight: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> Path<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }

        public func pathCount<Count: Numeric>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            as type: Count.Type = Int.self
        ) -> Count? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        public func stronglyConnectedComponents() -> StronglyConnectedComponentsResult<VertexDescriptor> { disabledTrait() }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_CONNECTIVITY
    extension DisabledAlgorithm: LongestPathAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func longestPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension ShortestPathAlgorithm {
        public static func dag<G: IncidenceGraph, W: AdditiveArithmetic & Comparable>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W>, G.VertexDescriptor: Hashable { disabledTrait() }
        public static func dag<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension LongestPathAlgorithm {
        public static func dag<G: IncidenceGraph, W: AdditiveArithmetic & Comparable>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W>, G.VertexDescriptor: Hashable { disabledTrait() }
        public static func dag<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension ShortestDistancesAlgorithm {
        public static func dag<G: TopologicallyOrderedGraph, W: AdditiveArithmetic & Comparable>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W>, G.VertexDescriptor: Hashable { disabledTrait() }
        public static func dag<G: TopologicallyOrderedGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension TopologicallyOrderedGraph where VertexDescriptor: Hashable {
        public func pathCounts<Count: FixedWidthInteger>(
            from source: VertexDescriptor,
            as type: Count.Type = Int.self
        ) -> [VertexDescriptor: Count]? { disabledTrait() }
        public func shortestDistances<W: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W]? { disabledTrait() }
        public func longestDistances<W: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W]? { disabledTrait() }
        public func longestPathSubgraph<W: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> FilteredGraphView<Self>? where EdgeDescriptor: Hashable { disabledTrait() }
    }
#endif
