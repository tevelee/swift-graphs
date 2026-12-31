#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    extension IsomorphismAlgorithm {
        /// Creates a Weisfeiler-Lehman isomorphism algorithm.
        ///
        /// - Parameter maxIterations: The maximum number of iterations to perform (default: 10)
        /// - Returns: A new Weisfeiler-Lehman isomorphism algorithm
        @inlinable
        public static func weisfeilerLehman<Graph: IncidenceGraph & VertexListGraph>(
            maxIterations: Int = 10
        ) -> Self where Self == WeisfeilerLehman<Graph>, Graph.VertexDescriptor: Hashable {
            .init(maxIterations: maxIterations)
        }
    }

    extension WeisfeilerLehman: IsomorphismAlgorithm {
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

    // MARK: - Enhanced Weisfeiler-Lehman Extension

    extension IsomorphismAlgorithm {
        /// Creates an enhanced Weisfeiler-Lehman isomorphism algorithm.
        ///
        /// - Parameter maxIterations: The maximum number of iterations to perform (default: 10)
        /// - Returns: A new enhanced Weisfeiler-Lehman isomorphism algorithm
        @inlinable
        public static func enhancedWeisfeilerLehman<Graph: IncidenceGraph & VertexListGraph>(
            maxIterations: Int = 10
        ) -> Self where Self == EnhancedWeisfeilerLehman<Graph>, Graph.VertexDescriptor: Hashable {
            .init(maxIterations: maxIterations)
        }
    }

    extension EnhancedWeisfeilerLehman: IsomorphismAlgorithm {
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
