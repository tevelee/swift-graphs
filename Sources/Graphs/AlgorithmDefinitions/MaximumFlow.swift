/// A protocol for maximum flow algorithms.
///
/// The built-in algorithms assign capacity to each edge occurrence. Flow follows the direction
/// of a directed edge. In an undirected graph, it can use an edge either way, up to its capacity.
/// The edge has a descriptor for each direction, and the one that points along the flow reports it.
/// Model independent capacities in opposite directions with two directed edges. Each flow and
/// capacity total must fit in `Flow`.
public protocol MaximumFlowAlgorithm<Graph, Flow>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable
    /// The flow type for edge capacities and flows.
    associatedtype Flow: AdditiveArithmetic & Comparable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Computes the maximum flow from source to sink.
    ///
    /// - Parameters:
    ///   - source: The source vertex
    ///   - sink: The sink vertex
    ///   - graph: The flow network graph
    ///   - observation: An optional algorithm observation
    /// - Returns: The maximum flow result
    func maximumFlow(
        from source: Graph.VertexDescriptor,
        to sink: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MaximumFlowResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Flow>

    /// Writes each original edge’s final flow and returns the total flow.
    func maximumFlow(
        from source: Graph.VertexDescriptor,
        to sink: Graph.VertexDescriptor,
        in graph: Graph,
        storingEdgeFlowsIn flows: inout some MutablePropertyMap<Graph.EdgeDescriptor, Flow>,
        observation: AlgorithmObservation<Event>?
    ) -> Flow
}

/// Result of a maximum flow computation.
public struct MaximumFlowResult<Vertex: Hashable, Edge: Hashable, Flow: AdditiveArithmetic & Comparable> {
    /// The maximum flow value.
    public let flowValue: Flow

    /// The total flow for each distinct descriptor. Repeated occurrences of the same
    /// descriptor contribute to one entry. Use distinct descriptors, as in `AdjacencyList`
    /// or `KeyedGraph`, to address parallel edges independently.
    ///
    /// An undirected edge has one entry for each direction. At most one of them is above zero.
    public let edgeFlows: [Edge: Flow]

    /// The total residual capacity for each distinct descriptor, summed across occurrences.
    public let residualCapacities: [Edge: Flow]

    // A listing may be single-pass. The maps cannot reconstruct repeated
    // occurrences or the position of an isolated vertex.
    @usableFromInline var inputOrder: (vertices: ArraySlice<Vertex>, edges: [Edge])?

    /// Edges crossing from the source side to the sink side, including repeated occurrences.
    public let cutEdges: [Edge]

    @usableFromInline let cutEdgeCounts: [Edge: Int]

    /// The source side vertices of the minimum cut.
    public let sourceSideVertices: Set<Vertex>

    /// The sink side vertices of the minimum cut.
    public let sinkSideVertices: Set<Vertex>

    /// Creates a maximum flow result using the supplied crossing descriptors for membership checks.
    ///
    /// Indexing the cut takes expected O(c) time for c crossings and O(d) space
    /// for d distinct crossing descriptors.
    ///
    /// - Parameters:
    ///   - flowValue: The maximum flow value
    ///   - edgeFlows: The flow through each edge
    ///   - residualCapacities: The residual capacity of each edge
    ///   - cutEdges: The minimum cut edges
    ///   - sourceSideVertices: The source side vertices of the minimum cut
    ///   - sinkSideVertices: The sink side vertices of the minimum cut
    @inlinable
    public init(
        flowValue: Flow,
        edgeFlows: [Edge: Flow],
        residualCapacities: [Edge: Flow],
        cutEdges: [Edge],
        sourceSideVertices: Set<Vertex>,
        sinkSideVertices: Set<Vertex>
    ) {
        self.init(
            edgeFlows: edgeFlows,
            residualCapacities: residualCapacities,
            cut: .init(cutWeight: flowValue, partitionA: sourceSideVertices, partitionB: sinkSideVertices, cutEdges: cutEdges)
        )
    }

    /// Combines the edge assignments and residual capacities with a source-to-sink minimum cut.
    ///
    /// The cut weight supplies the flow value. Partition A contains the source and partition B
    /// contains the sink. List crossings from A to B, including repeated occurrences.
    /// The result preserves the cut's membership lookups, including opposite incidences
    /// recognized by a cut built with an undirected graph.
    ///
    /// Construction does not check the supplied certificate. For fixed-width integer flows,
    /// call ``verify(in:from:to:capacity:)`` to check the result against the network.
    /// - Complexity: O(1). The result shares the cut's membership index.
    @_disfavoredOverload
    @inlinable
    public init(edgeFlows: [Edge: Flow], residualCapacities: [Edge: Flow], cut: MinimumCutResult<Vertex, Edge, Flow>) {
        self.flowValue = cut.cutWeight
        self.edgeFlows = edgeFlows
        self.residualCapacities = residualCapacities
        self.cutEdges = cut.cutEdges
        self.cutEdgeCounts = cut.cutEdgeCounts
        self.sourceSideVertices = cut.partitionA
        self.sinkSideVertices = cut.partitionB
    }

    /// Get the flow through a specific edge.
    ///
    /// - Parameter edge: The edge to get the flow for.
    /// - Returns: The flow through the edge.
    @inlinable
    public func flow(through edge: Edge) -> Flow {
        edgeFlows[edge] ?? .zero
    }

    /// Get the residual capacity of a specific edge.
    ///
    /// - Parameter edge: The edge to get the residual capacity for.
    /// - Returns: The residual capacity of the edge.
    @inlinable
    public func residualCapacity(of edge: Edge) -> Flow {
        residualCapacities[edge] ?? .zero
    }

    /// Checks membership using the saved cut’s index in expected O(1) time.
    ///
    /// Built-in strategies recognize both incidences of an undirected crossing.
    /// On directed graphs, only edges from the source side to the sink side qualify.
    /// To inspect the direction of each crossing, use ``cutEdges``.
    ///
    /// - Parameter edge: The edge to check.
    /// - Returns: True if the edge is part of the minimum cut.
    @inlinable
    public func isCutEdge(_ edge: Edge) -> Bool {
        cutEdgeCounts[edge] != nil
    }
}

extension MaximumFlowResult: Sendable where Vertex: Sendable, Edge: Sendable, Flow: Sendable {}

extension MaximumFlowResult: PropertyMap {
    /// The flow through this edge descriptor, or zero when absent, just like `flow(through:)`.
    /// Use `edgeFlows[edge]` to distinguish a missing assignment from a recorded zero.
    @inlinable
    public subscript(edge: Edge) -> Flow { flow(through: edge) }
}

extension ObservedAlgorithm: MaximumFlowAlgorithm where Base: MaximumFlowAlgorithm {
    public typealias Graph = Base.Graph
    public typealias Flow = Base.Flow

    @inlinable
    public func maximumFlow(
        from source: Base.Graph.VertexDescriptor,
        to sink: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> MaximumFlowResult<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Flow> {
        withObservation(observation) { base, combined in base.maximumFlow(from: source, to: sink, in: graph, observation: combined) }
    }

    @inlinable
    public func maximumFlow(
        from source: Base.Graph.VertexDescriptor,
        to sink: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        storingEdgeFlowsIn flows: inout some MutablePropertyMap<Base.Graph.EdgeDescriptor, Base.Flow>,
        observation: AlgorithmObservation<Base.Event>?
    ) -> Base.Flow {
        withObservation(observation) { base, combined in
            base.maximumFlow(from: source, to: sink, in: graph, storingEdgeFlowsIn: &flows, observation: combined)
        }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
    /// Finds the greatest flow from `source` to `sink` under the strategy’s capacities.
    ///
    /// For example, `.dinic(capacity: .unit)` allows one unit per edge.
    /// Read `flowValue` for the total, `flow(through:)` for an edge assignment
    /// and `cutEdges` for the edges crossing the minimum cut.
    @inlinable
    public func maximumFlow<Flow: AdditiveArithmetic & Comparable>(
        from source: VertexDescriptor,
        to sink: VertexDescriptor,
        using algorithm: some MaximumFlowAlgorithm<Self, Flow>
    ) -> MaximumFlowResult<VertexDescriptor, EdgeDescriptor, Flow> {
        algorithm.maximumFlow(from: source, to: sink, in: self, observation: nil)
    }

    /// Writes the total flow for each distinct descriptor, including zero on unused edges.
    ///
    /// Inside `withTaskCancellation`, the built-in strategies and default map adapter
    /// return zero on interruption. Writes already delivered to the map remain visible.
    /// Use the total and the map only after the cancellation scope succeeds.
    @inlinable
    public func maximumFlow<Flow>(
        from source: VertexDescriptor,
        to sink: VertexDescriptor,
        storingEdgeFlowsIn flows: inout some MutablePropertyMap<EdgeDescriptor, Flow>,
        using algorithm: some MaximumFlowAlgorithm<Self, Flow>
    ) -> Flow {
        algorithm.maximumFlow(from: source, to: sink, in: self, storingEdgeFlowsIn: &flows, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        /// Finds the greatest flow from `source` to `sink` using Edmonds–Karp.
        ///
        /// Use `capacity: .value` to read capacities stored on the edges.
        /// To write assignments to your own map and get just the total,
        /// pass `storingEdgeFlowsIn:`.
        ///
        /// - Parameters:
        ///   - source: The vertex that supplies the flow.
        ///   - sink: The vertex that receives the flow.
        ///   - capacity: The maximum amount each edge can carry.
        /// - Returns: The total `flowValue`, edge assignments and a minimum cut.
        @inlinable
        public func maximumFlow<Flow: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to sink: VertexDescriptor,
            capacity: CostDefinition<Self, Flow>
        ) -> MaximumFlowResult<VertexDescriptor, EdgeDescriptor, Flow> {
            maximumFlow(from: source, to: sink, using: .edmondsKarp(capacity: capacity))
        }

        /// Returns the maximum flow value and writes edge flows using Edmonds–Karp.
        ///
        /// The map receives one total per distinct edge descriptor, including zero
        /// for unused edges. Inside `withTaskCancellation`, writes can survive an
        /// interruption. Read the map only after the cancellation scope succeeds.
        @inlinable
        public func maximumFlow<Flow: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to sink: VertexDescriptor,
            capacity: CostDefinition<Self, Flow>,
            storingEdgeFlowsIn flows: inout some MutablePropertyMap<EdgeDescriptor, Flow>
        ) -> Flow {
            maximumFlow(from: source, to: sink, storingEdgeFlowsIn: &flows, using: .edmondsKarp(capacity: capacity))
        }
    }
#endif

extension MaximumFlowAlgorithm {
    /// Computes maximum flow without observing algorithm events.
    @inlinable
    public func maximumFlow(
        from source: Graph.VertexDescriptor,
        to sink: Graph.VertexDescriptor,
        in graph: Graph
    ) -> MaximumFlowResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Flow> {
        maximumFlow(from: source, to: sink, in: graph, observation: nil)
    }

    /// Copies the strategy’s saved totals into caller-owned storage without rereading the graph.
    ///
    /// Supply one entry in `edgeFlows` for every distinct descriptor, including zero
    /// for unused edges and both directions of an undirected link. The adapter writes
    /// each entry once, in unspecified order.
    @inlinable
    public func maximumFlow(
        from source: Graph.VertexDescriptor,
        to sink: Graph.VertexDescriptor,
        in graph: Graph,
        storingEdgeFlowsIn flows: inout some MutablePropertyMap<Graph.EdgeDescriptor, Flow>,
        observation: AlgorithmObservation<Event>?
    ) -> Flow {
        let cancellation = GraphCancellation(Graph.self)
        guard let result = cancellation.checkedRead(maximumFlow(from: source, to: sink, in: graph, observation: observation)) else {
            return .zero
        }
        cancellation.forEach(result.edgeFlows) { edge, amount in
            flows[edge] = amount
        }
        return cancellation.hasRunOut ? .zero : result.flowValue
    }
}
