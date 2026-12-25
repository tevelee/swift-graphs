#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension HamiltonianPathAlgorithm {
        /// Creates a backtracking Hamiltonian path algorithm.
        ///
        /// - Returns: A new backtracking Hamiltonian path algorithm
        @inlinable
        public static func backtracking<Graph>() -> Self where Self == BacktrackingHamiltonianPath<Graph> {
            .init()
        }
    }

    extension BacktrackingHamiltonianPath: HamiltonianPathAlgorithm {
        @inlinable
        public func hamiltonianPath(in graph: Graph) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            hamiltonianPath(in: graph, observation: nil)
        }

        @inlinable
        public func hamiltonianPath(from source: Graph.VertexDescriptor, in graph: Graph) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            hamiltonianPath(from: source, in: graph, observation: nil)
        }

        @inlinable
        public func hamiltonianPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            hamiltonianPath(from: source, to: destination, in: graph, observation: nil)
        }
    }
#endif
