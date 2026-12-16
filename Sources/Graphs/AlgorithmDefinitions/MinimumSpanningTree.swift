/// Selects minimum-weight links for the components of an undirected graph.
///
/// A graph-wide strategy includes every vertex, even isolates. Prim with an
/// explicit start covers just that component. Use `undirected()` when each
/// stored edge represents travel in both directions.
public protocol MinimumSpanningTreeAlgorithm<Graph, Weight>: AlgorithmObserving {
    /// The graph supplying the original descriptors and properties.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable
    /// The weight type for edge costs.
    associatedtype Weight: AdditiveArithmetic & Comparable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Selects one tree per covered component, including singletons.
    func minimumSpanningForest(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MinimumSpanningForest<Graph, Weight>
}

extension MinimumSpanningTreeAlgorithm {
    /// Selects the forest without observing algorithm events.
    public func minimumSpanningForest(in graph: Graph) -> MinimumSpanningForest<Graph, Weight> {
        minimumSpanningForest(in: graph, observation: nil)
    }

    /// Returns a tree when the selected forest has exactly one component.
    public func minimumSpanningTree(
        in graph: Graph,
        observation: AlgorithmObservation<Event>? = nil
    ) -> MinimumSpanningTree<Graph, Weight>? {
        MinimumSpanningTree(minimumSpanningForest(in: graph, observation: observation))
    }
}

extension ObservedAlgorithm: MinimumSpanningTreeAlgorithm where Base: MinimumSpanningTreeAlgorithm {
    public typealias Graph = Base.Graph
    public typealias Weight = Base.Weight

    /// Preserves the order of the strategy and caller observations.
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
    public func minimumSpanningTree<Weight>(
        using algorithm: some MinimumSpanningTreeAlgorithm<Self, Weight>
    ) -> MinimumSpanningTree<Self, Weight>? {
        algorithm.minimumSpanningTree(in: self)
    }

    /// Spans each component, including isolated vertices. An empty graph gives an empty forest.
    /// Prim with an explicit start spans only the component containing that vertex.
    public func minimumSpanningForest<Weight>(
        using algorithm: some MinimumSpanningTreeAlgorithm<Self, Weight>
    ) -> MinimumSpanningForest<Self, Weight> {
        algorithm.minimumSpanningForest(in: self)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension IncidenceGraph where Self: EdgeListGraph & VertexListGraph, VertexDescriptor: Hashable {
        /// Uses Kruskal's algorithm. Returns nil for an empty or disconnected graph.
        public func minimumSpanningTree<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumSpanningTree<Self, Weight>? {
            minimumSpanningTree(using: .kruskal(weight: weight))
        }

        /// Uses Kruskal's algorithm to span all components, including isolated vertices.
        public func minimumSpanningForest<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumSpanningForest<Self, Weight> {
            minimumSpanningForest(using: .kruskal(weight: weight))
        }
    }
#endif
