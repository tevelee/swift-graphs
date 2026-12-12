extension PlanarPropertyAlgorithm {
    /// Selects the Left–Right decision with the legacy Hopcroft–Tarjan event types.
    /// Prefer `.leftRight()` for new callers.
    @inlinable
    public static func hopcroftTarjan<Graph>() -> Self where Self == HopcroftTarjanPlanarPropertyAlgorithm<Graph> {
        .init()
    }
}

extension HopcroftTarjanPlanarPropertyAlgorithm: PlanarPropertyAlgorithm {}
