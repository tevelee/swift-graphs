#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    // Without a numeric edge value, Swift needs a concrete flow type to diagnose
    // the shorthand. UInt matches the suggested unit capacity.
    extension MaximumFlowAlgorithm {
        @_disfavoredOverload
        @available(
            *,
            unavailable,
            message: "Pass 'capacity: .unit' for one unit per edge or 'capacity: .value(…)' to read a field of the stored value."
        )
        public static func dinic<G>() -> Self where Self == Dinic<G, UInt> {
            fatalError("unavailable")
        }

        @_disfavoredOverload
        @available(
            *,
            unavailable,
            message: "Pass 'capacity: .unit' for one unit per edge or 'capacity: .value(…)' to read a field of the stored value."
        )
        public static func edmondsKarp<G>() -> Self where Self == EdmondsKarp<G, UInt> {
            fatalError("unavailable")
        }

        @_disfavoredOverload
        @available(
            *,
            unavailable,
            message: "Pass 'capacity: .unit' for one unit per edge or 'capacity: .value(…)' to read a field of the stored value."
        )
        public static func fordFulkerson<G>() -> Self where Self == FordFulkerson<G, UInt> {
            fatalError("unavailable")
        }
    }
#endif
