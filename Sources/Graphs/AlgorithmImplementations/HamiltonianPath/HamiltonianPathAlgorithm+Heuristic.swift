#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension HamiltonianPathAlgorithm {
        /// Creates a heuristic Hamiltonian path algorithm.
        ///
        /// - Parameter heuristic: The heuristic strategy to use (default: .degreeBased)
        /// - Returns: A new heuristic Hamiltonian path algorithm
        @inlinable
        public static func heuristic<Graph>(_ heuristic: HeuristicHamiltonianPath<Graph>.Heuristic = .degreeBased) -> Self
        where Self == HeuristicHamiltonianPath<Graph> {
            .init(heuristic: heuristic)
        }
    }

    extension HeuristicHamiltonianPath: HamiltonianPathAlgorithm {
        /// Searches for a path through every vertex. The heuristic can miss one that exists.
        @inlinable
        public func hamiltonianPath(in graph: Graph) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            hamiltonianPath(in: graph, observation: nil)
        }

        /// Searches for a path through every vertex that starts at the source. The heuristic can miss one that exists.
        @inlinable
        public func hamiltonianPath(from source: Graph.VertexDescriptor, in graph: Graph) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            hamiltonianPath(from: source, in: graph, observation: nil)
        }

        /// Searches for a path through every vertex between two endpoints. The heuristic can miss one that exists.
        @inlinable
        public func hamiltonianPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            hamiltonianPath(from: source, to: destination, in: graph, observation: nil)
        }
    }
#endif
