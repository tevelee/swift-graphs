#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension CentralityAlgorithm {
        /// Scores each vertex by the reciprocal of its mean hop count to the other vertices.
        ///
        /// A vertex scores zero if it cannot reach every other vertex or is alone.
        /// Use `closeness(using:)` to measure distances with a different search.
        @inlinable
        public static func closeness<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == ClosenessCentrality<Graph>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }
#endif
