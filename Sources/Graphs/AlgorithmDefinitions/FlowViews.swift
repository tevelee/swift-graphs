extension MaximumFlowResult {
    /// One positive-capacity arc in the residual network.
    public struct ResidualArc {
        /// Original edge represented by this arc.
        public let original: Edge
        /// Whether this arc allows undoing flow.
        public let isReverse: Bool
        /// Amount that may still be sent along this arc.
        public let capacity: Flow

        @inlinable
        init(original: Edge, isReverse: Bool, capacity: Flow) {
            self.original = original
            self.isReverse = isReverse
            self.capacity = capacity
        }
    }
    /// Materializes the residual network from the same graph used for the flow computation.
    /// Flows aggregate equal descriptors, so each descriptor contributes at most one arc per direction.
    /// An undirected edge has a descriptor for each direction, and both contribute.
    @inlinable
    public func residualGraph<G: IncidenceGraph<Vertex, Edge> & VertexListGraph & EdgeListGraph>(
        in graph: G
    )
        -> KeyedGraph<Vertex, Void, ResidualArc>
    {
        let cancellation = GraphCancellation(G.self)
        var result = KeyedGraph<Vertex, Void, ResidualArc>()
        cancellation.forEach(graph.vertices()) { result[$0] = () }
        var seen = Set<Edge>()
        func add(_ edge: Edge) {
            guard seen.insert(edge).inserted, let a = graph.source(of: edge), !cancellation.hasRunOut,
                let b = graph.destination(of: edge), !cancellation.hasRunOut
            else { return }
            let remaining = residualCapacity(of: edge)
            let sent = flow(through: edge)
            if remaining > .zero {
                result.addEdge(from: a, to: b, value: .init(original: edge, isReverse: false, capacity: remaining))
            }
            if sent > .zero {
                result.addEdge(from: b, to: a, value: .init(original: edge, isReverse: true, capacity: sent))
            }
        }
        if let both = graph.edgesInBothDirections() {
            cancellation.forEach(both, add)
        } else {
            cancellation.forEach(graph.edges(), add)
        }
        return cancellation.hasRunOut ? .init() : result
    }

    /// Original edges with a recorded zero residual capacity, in graph order, including repeated occurrences.
    @inlinable
    public func saturatedEdges<G: EdgeListGraph>(in graph: G) -> [Edge] where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        let cancellation = GraphCancellation(G.self)
        var saturated: [Edge] = []
        cancellation.forEach(graph.edges()) { edge in
            if residualCapacities[edge] == Flow.zero { saturated.append(edge) }
        }
        return cancellation.hasRunOut ? [] : saturated
    }

    /// Original edges with a recorded zero residual capacity, in graph order, including repeated occurrences.
    ///
    /// In an undirected graph, the descriptor gives the direction in which the edge is full.
    @inlinable
    public func saturatedEdges<G: IncidenceGraph<Vertex, Edge> & EdgeListGraph>(in graph: G) -> [Edge] {
        let cancellation = GraphCancellation(G.self)
        var saturated: [Edge] = []
        func add(_ edge: Edge) {
            if residualCapacities[edge] == Flow.zero { saturated.append(edge) }
        }
        if let both = graph.edgesInBothDirections() {
            cancellation.forEach(both, add)
        } else {
            cancellation.forEach(graph.edges(), add)
        }
        return cancellation.hasRunOut ? [] : saturated
    }
}
extension MaximumFlowResult where Flow: Numeric {
    /// The saved source-to-sink minimum cut, with the source in partition A.
    @inlinable
    public var minimumCut: MinimumCutResult<Vertex, Edge, Flow> {
        .init(cutWeight: flowValue, partitionA: sourceSideVertices, partitionB: sinkSideVertices, cutEdges: cutEdges)
    }
}
