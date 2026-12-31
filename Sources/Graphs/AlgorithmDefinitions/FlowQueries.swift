/// Flow computations between a source and a sink.
///
/// Each operation starts a fresh computation with its own capacities.
/// Keep the result to inspect edge flows or read the minimum cut.
///
/// Built-in strategies use the edge list when available. Otherwise they read
/// the outgoing row of each distinct listed vertex once, in vertex order.
/// With single-pass inputs, supply a fresh graph for each computation.
#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
public struct FlowQueries<Base: IncidenceGraph & VertexListGraph>
where Base.VertexDescriptor: Hashable, Base.EdgeDescriptor: Hashable {
    @usableFromInline let graph: Base
    @usableFromInline let source: Base.VertexDescriptor
    @usableFromInline let sink: Base.VertexDescriptor

    @inlinable
    init(_ graph: Base, from source: Base.VertexDescriptor, to sink: Base.VertexDescriptor) {
        self.graph = graph
        self.source = source
        self.sink = sink
    }

    /// Computes maximum flow. Use `.dinic()` for stored numeric capacities or `.dinic(capacity: .unit)` for one unit per edge.
    @inlinable
    public func maximum<Flow: AdditiveArithmetic & Comparable>(
        using algorithm: some MaximumFlowAlgorithm<Base, Flow>
    ) -> MaximumFlowResult<Base.VertexDescriptor, Base.EdgeDescriptor, Flow> {
        algorithm.maximumFlow(from: source, to: sink, in: graph, observation: nil)
    }

    /// Writes the total flow for each distinct descriptor, including zero on unused edges.
    ///
    /// Inside `withTaskCancellation`, the built-in strategies and default map adapter
    /// return zero on interruption. Writes already delivered to the map remain visible.
    /// Use the total and the map only after the cancellation scope succeeds.
    @inlinable
    public func maximum<Flow>(
        storingEdgeFlowsIn flows: inout some MutablePropertyMap<Base.EdgeDescriptor, Flow>,
        using algorithm: some MaximumFlowAlgorithm<Base, Flow>
    ) -> Flow {
        algorithm.maximumFlow(from: source, to: sink, in: graph, storingEdgeFlowsIn: &flows, observation: nil)
    }

    /// Computes maximum flow with Edmonds–Karp using the capacity of each edge.
    @inlinable
    public func maximum<Flow: AdditiveArithmetic & Comparable>(
        capacity: CostDefinition<Base, Flow>
    ) -> MaximumFlowResult<Base.VertexDescriptor, Base.EdgeDescriptor, Flow> {
        maximum(using: .edmondsKarp(capacity: capacity))
    }

    /// Computes maximum flow with Edmonds–Karp and writes it into the supplied edge map.
    @inlinable
    public func maximum<Flow: AdditiveArithmetic & Comparable>(
        capacity: CostDefinition<Base, Flow>,
        storingEdgeFlowsIn flows: inout some MutablePropertyMap<Base.EdgeDescriptor, Flow>
    ) -> Flow {
        maximum(storingEdgeFlowsIn: &flows, using: .edmondsKarp(capacity: capacity))
    }

    /// Finds the cheapest flow with the chosen strategy. For one unit per edge, pass `capacity: .uniform(1)` to the strategy.
    /// Omit the demand for a minimum-cost maximum flow.
    @inlinable
    public func minimumCost<Value: AdditiveArithmetic & Comparable & SignedNumeric>(
        demand: Value? = nil,
        using algorithm: some MinimumCostFlowAlgorithm<Base, Value>
    ) -> MinimumCostFlowResult<Base.VertexDescriptor, Base.EdgeDescriptor, Value> {
        algorithm.minimumCostFlow(from: source, to: sink, demand: demand, in: graph, observation: nil)
    }

    /// Uses successive shortest paths. For one unit per edge and stored signed prices, pass `capacity: .uniform(1), unitCost: .value`.
    /// With no demand, sends as much flow as possible at minimum cost.
    /// Read `isFeasible` to check whether the requested amount could be sent.
    @inlinable
    public func minimumCost<Value: AdditiveArithmetic & Comparable & SignedNumeric>(
        capacity: CostDefinition<Base, Value>,
        unitCost: CostDefinition<Base, Value>,
        demand: Value? = nil
    ) -> MinimumCostFlowResult<Base.VertexDescriptor, Base.EdgeDescriptor, Value> {
        minimumCost(
            demand: demand,
            using: .successiveShortestPaths(capacity: capacity, unitCost: unitCost)
        )
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension FlowQueries: Sendable where Base: Sendable, Base.VertexDescriptor: Sendable {}
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
    /// Selects the endpoints for maximum flow and minimum-cost flow.
    /// This step reads no vertices, edges or capacities.
    @inlinable
    public func flow(from source: VertexDescriptor, to sink: VertexDescriptor) -> FlowQueries<Self> {
        .init(self, from: source, to: sink)
    }
}
