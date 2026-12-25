#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension DiracPropertyAlgorithm {
        /// Creates a standard Dirac property algorithm.
        ///
        /// - Returns: A new standard Dirac property algorithm
        @inlinable
        public static func standard<Graph>() -> Self where Self == DiracProperty<Graph> {
            .init()
        }
    }

    extension DiracProperty: DiracPropertyAlgorithm {}
#endif
