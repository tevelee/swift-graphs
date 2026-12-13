extension MaxFlowResult {
    /// One positive-capacity arc in the residual network.
    public struct ResidualArc {
        /// Original edge represented by this arc.
        public let original: Edge
        /// Whether this arc allows undoing flow.
        public let isReverse: Bool
        /// Amount that may still be sent along this arc.
        public let capacity: Flow
    }
    /// Materializes the residual network from the same graph used for the flow computation.
    /// Flows aggregate equal descriptors, so each descriptor contributes at most one arc per direction.
    public func residualGraph<G: IncidenceGraph<Vertex, Edge> & VertexListGraph & EdgeListGraph>(
        in graph: G
    )
        -> KeyedGraph<Vertex, Void, ResidualArc>
    {
        var result = KeyedGraph<Vertex, Void, ResidualArc>()
        for vertex in graph.vertices() { result[vertex] = () }
        var seen = Set<Edge>()
        for edge in graph.edges() where seen.insert(edge).inserted {
            guard let a = graph.source(of: edge), let b = graph.destination(of: edge) else { continue }
            let remaining = residualCapacity(of: edge)
            let sent = flow(through: edge)
            if remaining > .zero {
                result.addEdge(from: a, to: b, value: .init(original: edge, isReverse: false, capacity: remaining))
            }
            if sent > .zero {
                result.addEdge(from: b, to: a, value: .init(original: edge, isReverse: true, capacity: sent))
            }
        }
        return result
    }

    /// Original edges with a recorded zero residual capacity, in graph order, including repeated occurrences.
    public func saturatedEdges<G: EdgeListGraph>(in graph: G) -> [Edge] where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        graph.edges().filter { residualCapacities[$0] == Flow.zero }
    }

}
extension MaxFlowResult where Flow: Numeric {
    /// The saved source-to-sink minimum cut, with the source in partition A.
    public var minimumCut: MinimumCutResult<Vertex, Edge, Flow> {
        .init(cutWeight: flowValue, partitionA: sourceSideVertices, partitionB: sinkSideVertices, cutEdges: minCutEdges)
    }
}
