extension PlanarPropertyAlgorithm {
    /// Selects the Left–Right decision with the legacy Boyer–Myrvold event types.
    /// Prefer `.leftRight()` for new callers.
    @inlinable
    public static func boyerMyrvold<Graph>() -> Self where Self == BoyerMyrvoldPlanarPropertyAlgorithm<Graph> {
        .init()
    }
}

extension BoyerMyrvoldPlanarPropertyAlgorithm: PlanarPropertyAlgorithm {}
