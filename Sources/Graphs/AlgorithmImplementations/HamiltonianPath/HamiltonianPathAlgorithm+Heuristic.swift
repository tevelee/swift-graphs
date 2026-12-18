#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension HamiltonianFactories {
        /// Orders candidates for a Hamiltonian path or cycle using the supplied heuristic.
        @inlinable
        public static func heuristic<Graph>(_ heuristic: HeuristicHamiltonian<Graph>.Heuristic = .degreeBased) -> Self
        where Self == HeuristicHamiltonian<Graph> {
            .init(heuristic: heuristic)
        }
    }

    extension HeuristicHamiltonian: HamiltonianPathAlgorithm, HamiltonianCycleAlgorithm {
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

        @inlinable
        public func hamiltonianCycle(in graph: Graph) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            hamiltonianCycle(in: graph, observation: nil)
        }
    }
#endif
