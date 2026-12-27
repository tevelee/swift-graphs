#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    extension BarabasiAlbert: RandomGraphAlgorithm {}

    extension RandomGraphAlgorithm {
        /// Creates a Barabasi-Albert random graph algorithm.
        ///
        /// - Parameter edgesPerVertex: The number of distinct earlier vertices that each new vertex joins, at least one.
        ///   A large graph has an average degree of about twice this number.
        /// - Returns: A new Barabasi-Albert random graph algorithm
        @inlinable
        public static func barabasiAlbert<Graph: MutableGraph & BidirectionalGraph>(
            edgesPerVertex: Int
        ) -> Self where Self == BarabasiAlbert<Graph>, Graph.VertexDescriptor: Hashable {
            .init(edgesPerVertex: edgesPerVertex)
        }
    }
#endif
