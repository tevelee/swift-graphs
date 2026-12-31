/// A protocol for minimum cost flow algorithms.
///
/// Minimum cost flow finds a flow from source to sink that minimizes the total cost,
/// subject to edge capacities. Each edge carries both a capacity (maximum flow) and a
/// cost (per-unit-of-flow charge). The algorithm either pushes as much flow as possible
/// at minimum cost (minimum cost maximum flow), or meets a specified demand at minimum cost.
///
/// Flow follows the direction of a directed edge. In an undirected graph, it can use an edge either
/// way, up to its capacity and at the same cost. The edge has a descriptor for each direction, and
/// the one that points along the flow reports it.
///
/// Use this when you need to:
/// - Route traffic or goods through a network as cheaply as possible
/// - Solve assignment and transportation problems
/// - Find minimum cost maximum flow
public protocol MinimumCostFlowAlgorithm<Graph, Value>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph
    where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable
    /// The numeric type used for both flow amounts and per-unit costs.
    associatedtype Value: AdditiveArithmetic & Comparable & SignedNumeric
    /// The event type published by the algorithm.
    associatedtype Event

    /// Computes the minimum cost flow from source to sink.
    ///
    /// - Parameters:
    ///   - source: The source vertex.
    ///   - sink: The sink vertex.
    ///   - demand: The required flow amount, or `nil` to compute minimum cost maximum flow.
    ///   - graph: The flow network graph.
    ///   - observation: An optional algorithm observation.
    /// - Returns: The minimum cost flow result.
    func minimumCostFlow(
        from source: Graph.VertexDescriptor,
        to sink: Graph.VertexDescriptor,
        demand: Value?,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MinimumCostFlowResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value>
}

/// Result of a minimum cost flow computation.
///
/// The result stores edge assignments and totals. It can cross task boundaries
/// when the edge descriptors and values are `Sendable`, even if the vertices are local to one task.
public struct MinimumCostFlowResult<Vertex: Hashable, Edge: Hashable, Value: AdditiveArithmetic & Comparable> {
    /// The total amount of flow achieved from source to sink.
    public let flowValue: Value

    /// The total cost of the flow (sum of flow × cost over all edges).
    public let totalCost: Value

    /// The flow assigned to each edge.
    public let edgeFlows: [Edge: Value]

    /// Whether the requested demand was fully satisfied.
    ///
    /// A completed search with no demand returns `true`. When the network cannot carry
    /// the requested amount, the result retains the achieved flow and returns `false`.
    /// With floating-point capacities, successive shortest paths checks the sum of the
    /// shipments before rounding. A shortfall can be too small to see in `flowValue`.
    /// Inside `withTaskCancellation`, an interrupted successive shortest paths search
    /// returns `false` with no edge assignments. The enclosing scope throws `CancellationError`.
    public let isFeasible: Bool

    /// Creates a new minimum cost flow result.
    @inlinable
    public init(flowValue: Value, totalCost: Value, edgeFlows: [Edge: Value], isFeasible: Bool) {
        self.flowValue = flowValue
        self.totalCost = totalCost
        self.edgeFlows = edgeFlows
        self.isFeasible = isFeasible
    }

    /// Looks up the flow assigned to an edge.
    ///
    /// - Parameter edge: The edge to query.
    /// - Returns: The recorded flow, or zero if the result has no entry for the edge.
    @inlinable
    public func flow(through edge: Edge) -> Value {
        edgeFlows[edge] ?? .zero
    }
}

extension MinimumCostFlowResult: Sendable where Edge: Sendable, Value: Sendable {}

extension MinimumCostFlowResult: PropertyMap {
    /// The flow through this edge descriptor, or zero when absent, just like `flow(through:)`.
    /// Use `edgeFlows[edge]` to distinguish a missing assignment from a recorded zero.
    @inlinable
    public subscript(edge: Edge) -> Value { flow(through: edge) }
}

extension ObservedAlgorithm: MinimumCostFlowAlgorithm where Base: MinimumCostFlowAlgorithm {
    public typealias Graph = Base.Graph
    public typealias Value = Base.Value

    @inlinable
    public func minimumCostFlow(
        from source: Base.Graph.VertexDescriptor,
        to sink: Base.Graph.VertexDescriptor,
        demand: Base.Value?,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> MinimumCostFlowResult<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Value> {
        withObservation(observation) { base, combined in
            base.minimumCostFlow(
                from: source,
                to: sink,
                demand: demand,
                in: graph,
                observation: combined
            )
        }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
    /// Computes the minimum cost flow using the specified algorithm.
    ///
    /// - Parameters:
    ///   - source: The source vertex.
    ///   - sink: The sink vertex.
    ///   - demand: The required flow amount, or `nil` for minimum cost maximum flow.
    ///   - algorithm: The minimum cost flow algorithm to use.
    /// - Returns: The minimum cost flow result.
    @inlinable
    public func minimumCostFlow<Value: AdditiveArithmetic & Comparable & SignedNumeric>(
        from source: VertexDescriptor,
        to sink: VertexDescriptor,
        demand: Value? = nil,
        using algorithm: some MinimumCostFlowAlgorithm<Self, Value>
    ) -> MinimumCostFlowResult<VertexDescriptor, EdgeDescriptor, Value> {
        algorithm.minimumCostFlow(from: source, to: sink, demand: demand, in: self, observation: nil)
    }
}

// MARK: - Default Implementation

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension IncidenceGraph
    where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        /// Computes the minimum cost flow using the Successive Shortest Paths algorithm. Use `capacity: .uniform(1), unitCost: .value` for one unit of capacity per edge.
        ///
        /// This is the default implementation. It finds minimum cost augmenting paths using
        /// SPFA and augments along them until maximum flow or the specified demand is reached.
        ///
        /// - Parameters:
        ///   - source: The source vertex.
        ///   - sink: The sink vertex.
        ///   - capacity: A definition of how to extract each edge's capacity.
        ///   - unitCost: A definition of how to extract each edge's per-unit-flow cost.
        ///   - demand: The required flow amount, or `nil` for minimum cost maximum flow.
        /// - Returns: The minimum cost flow result.
        @inlinable
        public func minimumCostFlow<Value: AdditiveArithmetic & Comparable & SignedNumeric>(
            from source: VertexDescriptor,
            to sink: VertexDescriptor,
            capacity: CostDefinition<Self, Value>,
            unitCost: CostDefinition<Self, Value>,
            demand: Value? = nil
        ) -> MinimumCostFlowResult<VertexDescriptor, EdgeDescriptor, Value> {
            minimumCostFlow(
                from: source,
                to: sink,
                demand: demand,
                using: .successiveShortestPaths(capacity: capacity, unitCost: unitCost)
            )
        }
    }
#endif

extension MinimumCostFlowAlgorithm {
    /// Computes minimum-cost flow without observing algorithm events.
    @inlinable
    public func minimumCostFlow(
        from source: Graph.VertexDescriptor,
        to sink: Graph.VertexDescriptor,
        demand: Value?,
        in graph: Graph
    ) -> MinimumCostFlowResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value> {
        minimumCostFlow(from: source, to: sink, demand: demand, in: graph, observation: nil)
    }
}
