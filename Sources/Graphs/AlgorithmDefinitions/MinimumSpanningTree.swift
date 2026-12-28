/// Selects one minimum-weight tree. An edge joins its endpoints whichever way it points.
///
/// Graph-wide strategies require a connected, nonempty graph for this query.
/// Component strategies such as Prim with a start vertex span just that component.
public protocol MinimumSpanningTreeAlgorithm<Graph, Weight>: AlgorithmObserving {
    /// The graph supplying the original descriptors and properties.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable
    /// The weight type for edge costs.
    associatedtype Weight: AdditiveArithmetic & Comparable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Returns nil when the requested vertices cannot be spanned by one tree.
    func minimumSpanningTree(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MinimumSpanningTree<Graph, Weight>?
}

extension MinimumSpanningTreeAlgorithm {
    /// Selects a single tree without observing algorithm events.
    @inlinable
    public func minimumSpanningTree(in graph: Graph) -> MinimumSpanningTree<Graph, Weight>? {
        minimumSpanningTree(in: graph, observation: nil)
    }
}

/// Spans every weakly connected component of a graph, including isolated vertices.
///
/// The default tree query runs the selection once and checks for a single component.
public protocol MinimumSpanningForestAlgorithm<Graph, Weight>: MinimumSpanningTreeAlgorithm {
    /// Returns one minimum-weight tree per component, or an empty forest for an empty graph.
    func minimumSpanningForest(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MinimumSpanningForest<Graph, Weight>
}

extension MinimumSpanningForestAlgorithm {
    /// Selects the forest without observing algorithm events.
    @inlinable
    public func minimumSpanningForest(in graph: Graph) -> MinimumSpanningForest<Graph, Weight> {
        minimumSpanningForest(in: graph, observation: nil)
    }

    /// Returns a tree when the graph has exactly one component.
    @inlinable
    public func minimumSpanningTree(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MinimumSpanningTree<Graph, Weight>? {
        MinimumSpanningTree(minimumSpanningForest(in: graph, observation: observation))
    }
}

extension ObservedAlgorithm: MinimumSpanningTreeAlgorithm where Base: MinimumSpanningTreeAlgorithm {
    // swift-format-ignore
    #if compiler(>=6.2) && compiler(<6.3)
        // Swift 6.2 needs a distinct witness name to reconstruct observed results in debug builds.
        @_spi(Swift62)
        @_implements(MinimumSpanningTreeAlgorithm, Graph)
        public typealias SpanningGraph = Base.Graph
        @_spi(Swift62)
        @_implements(MinimumSpanningTreeAlgorithm, Weight)
        public typealias SpanningWeight = Base.Weight
    #endif
    public typealias Graph = Base.Graph
    public typealias Weight = Base.Weight

    /// Forwards the tree query with both observations in attachment order.
    @inlinable
    public func minimumSpanningTree(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> MinimumSpanningTree<Base.Graph, Base.Weight>? {
        withObservation(observation) { base, combined in base.minimumSpanningTree(in: graph, observation: combined) }
    }
}

extension ObservedAlgorithm: MinimumSpanningForestAlgorithm where Base: MinimumSpanningForestAlgorithm {
    /// Preserves the order of the strategy and caller observations.
    @inlinable
    public func minimumSpanningForest(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> MinimumSpanningForest<Base.Graph, Base.Weight> {
        withObservation(observation) { base, combined in base.minimumSpanningForest(in: graph, observation: combined) }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the minimum spanning tree, or nil for empty or disconnected coverage.
    /// Prim with an explicit start spans only the component containing that vertex.
    @inlinable
    public func minimumSpanningTree<Weight>(
        using algorithm: some MinimumSpanningTreeAlgorithm<Self, Weight>
    ) -> MinimumSpanningTree<Self, Weight>? {
        algorithm.minimumSpanningTree(in: self)
    }

    /// Spans each component, including isolated vertices. An empty graph gives an empty forest.
    @inlinable
    public func minimumSpanningForest<Weight>(
        using algorithm: some MinimumSpanningForestAlgorithm<Self, Weight>
    ) -> MinimumSpanningForest<Self, Weight> {
        algorithm.minimumSpanningForest(in: self)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        // A tree strategy can select just one component. Prefer a real forest conformance when available.
        @_disfavoredOverload
        @available(
            *,
            unavailable,
            message: "A forest must span every component. Omit Prim's start vertex for a forest or use 'minimumSpanningTree(using:)' for one component."
        )
        public func minimumSpanningForest<Weight>(
            using algorithm: some MinimumSpanningTreeAlgorithm<Self, Weight>
        ) -> MinimumSpanningForest<Self, Weight> {
            fatalError("unavailable")
        }
    #endif
}

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension IncidenceGraph where Self: EdgeListGraph & VertexListGraph, VertexDescriptor: Hashable {
        /// Uses Kruskal's algorithm. Returns nil for an empty or disconnected graph.
        @inlinable
        public func minimumSpanningTree<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumSpanningTree<Self, Weight>? {
            minimumSpanningTree(using: .kruskal(weight: weight))
        }

        /// Uses Kruskal's algorithm to span all components, including isolated vertices.
        @inlinable
        public func minimumSpanningForest<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumSpanningForest<Self, Weight> {
            minimumSpanningForest(using: .kruskal(weight: weight))
        }
    }
#endif
