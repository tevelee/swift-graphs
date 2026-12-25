#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    extension ErdosRenyi: RandomGraphAlgorithm {}

    extension RandomGraphAlgorithm {
        /// Draws one directed edge per successful trial, from earlier to later inserted vertex.
        /// Return a finite probability in 0...1 for each pair.
        @inlinable
        public static func independentEdges<G: RandomGraphConstructible>(
            _ probability: @escaping (G.VertexDescriptor, G.VertexDescriptor) -> Double
        ) -> Self where Self == ErdosRenyi<G>, G.VertexDescriptor: Hashable {
            .init(probability: probability)
        }

        /// Creates an Erdos-Renyi random graph algorithm.
        ///
        /// - Parameter edgeProbability: The probability of including each possible edge (0.0 to 1.0)
        /// - Returns: A new Erdos-Renyi random graph algorithm
        @inlinable
        public static func erdosRenyi<Graph: RandomGraphConstructible>(
            edgeProbability: Double
        ) -> Self where Self == ErdosRenyi<Graph>, Graph.VertexDescriptor: Hashable {
            .init(edgeProbability: edgeProbability)
        }
    }
#endif
