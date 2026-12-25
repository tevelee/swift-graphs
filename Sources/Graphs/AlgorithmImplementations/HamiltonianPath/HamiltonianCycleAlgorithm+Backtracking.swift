#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension HamiltonianCycleAlgorithm where Self: HamiltonianPathAlgorithm {
        /// Creates a backtracking Hamiltonian cycle algorithm.
        ///
        /// - Returns: A new backtracking Hamiltonian cycle algorithm
        @inlinable
        public static func backtracking<Graph>() -> Self where Self == BacktrackingHamiltonianPath<Graph> {
            .init()
        }
    }

    extension BacktrackingHamiltonianPath: HamiltonianCycleAlgorithm {}
#endif
