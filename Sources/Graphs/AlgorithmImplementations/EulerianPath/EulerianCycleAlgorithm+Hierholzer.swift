#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension EulerianCycleAlgorithm where Self: EulerianPathAlgorithm {
        /// Creates a Hierholzer algorithm for finding Eulerian cycles.
        ///
        /// - Returns: A Hierholzer algorithm instance.
        @inlinable
        public static func hierholzer<Graph>() -> Self where Self == Hierholzer<Graph> {
            .init()
        }
    }

    extension Hierholzer: EulerianCycleAlgorithm {}
#endif
