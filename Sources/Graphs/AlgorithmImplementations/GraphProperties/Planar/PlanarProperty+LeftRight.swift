#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    extension PlanarPropertyAlgorithm {
        /// Creates a Left-Right planar property algorithm.
        ///
        /// - Returns: A new Left-Right planar property algorithm
        @inlinable
        public static func leftRight<Graph>() -> Self where Self == LeftRightPlanarProperty<Graph> {
            .init()
        }
    }

    extension LeftRightPlanarProperty: PlanarPropertyAlgorithm {}
#endif
