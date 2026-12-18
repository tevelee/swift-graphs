#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension AlgorithmObserving {
        /// Finds an Eulerian path or cycle with Hierholzer’s algorithm.
        @inlinable
        public static func hierholzer<Graph>() -> Self where Self == Hierholzer<Graph> {
            .init()
        }
    }

    extension Hierholzer: EulerianPathAlgorithm, EulerianCycleAlgorithm {}
#endif
