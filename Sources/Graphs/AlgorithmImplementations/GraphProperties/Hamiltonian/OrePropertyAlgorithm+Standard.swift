#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension OrePropertyAlgorithm {
        /// Creates a standard Ore property algorithm.
        ///
        /// - Returns: A new standard Ore property algorithm
        @inlinable
        public static func standard<Graph>() -> Self where Self == OreProperty<Graph> {
            .init()
        }
    }

    extension OreProperty: OrePropertyAlgorithm {}
#endif
