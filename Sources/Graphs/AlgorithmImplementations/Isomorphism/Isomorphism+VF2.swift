#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension IsomorphismAlgorithm where Graph: IncidenceGraph & VertexListGraph & EdgeListGraph {
        /// Creates a VF2 isomorphism algorithm.
        ///
        /// - Returns: A new VF2 isomorphism algorithm
        @inlinable
        public static func vf2<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>() -> Self
        where Self == VF2Isomorphism<Graph>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }

    extension VF2Isomorphism: IsomorphismAlgorithm {
        /// Whether the graphs have an exact mapping between them.
        @inlinable
        public func areIsomorphic(_ graph1: Graph, _ graph2: Graph) -> Bool {
            areIsomorphic(graph1, graph2, observation: nil)
        }

        /// Finds an exact mapping from the vertices of `graph1` to those of `graph2`, or `nil` when there is none.
        @inlinable
        public func findIsomorphism(_ graph1: Graph, _ graph2: Graph) -> [Graph.VertexDescriptor: Graph.VertexDescriptor]? {
            findIsomorphism(graph1, graph2, observation: nil)
        }
    }
#endif
