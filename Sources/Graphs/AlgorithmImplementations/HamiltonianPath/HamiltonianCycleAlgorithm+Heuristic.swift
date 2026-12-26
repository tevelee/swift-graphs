#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension HamiltonianCycleAlgorithm where Self: HamiltonianPathAlgorithm {
        /// Creates a heuristic Hamiltonian cycle algorithm.
        ///
        /// - Parameter heuristic: The heuristic strategy to use (default: .degreeBased)
        /// - Returns: A new heuristic Hamiltonian cycle algorithm
        @inlinable
        public static func heuristic<Graph>(_ heuristic: HeuristicHamiltonianPath<Graph>.Heuristic = .degreeBased) -> Self
        where Self == HeuristicHamiltonianPath<Graph> {
            .init(heuristic: heuristic)
        }
    }

    extension HeuristicHamiltonianPath: HamiltonianCycleAlgorithm {
        /// Searches for a cycle through every vertex. The heuristic can miss one that exists.
        @inlinable
        public func hamiltonianCycle(in graph: Graph) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            hamiltonianCycle(in: graph, observation: nil)
        }
    }
#endif
