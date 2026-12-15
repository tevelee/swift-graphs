extension PlanarPropertyAlgorithm {
    /// Creates an Euler formula-based planar property algorithm.
    ///
    /// - Returns: A new Euler formula-based planar property algorithm
    @inlinable
    public static func eulerFormula<Graph>() -> Self where Self == EulerFormulaPlanarPropertyAlgorithm<Graph> {
        .init()
    }
}

extension EulerFormulaPlanarPropertyAlgorithm: PlanarPropertyAlgorithm {}

extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
    /// Tests Euler’s necessary edge bound on the underlying simple undirected graph.
    ///
    /// Counts alone suffice when the stored edge count fits the bound. Otherwise this
    /// examines distinct non-loop edges until a violation is proved or the edges run out.
    ///
    /// - Parameter assumingSimpleGraph: Pass `true` when the caller guarantees that each
    ///   edge represents a distinct unordered pair of different vertices. In this case only
    ///   the vertex and edge counts are read, including when the bound is exceeded.
    /// - Returns: `false` if the edge count proves nonplanarity. A result of `true` leaves planarity undecided.
    @inlinable
    public func satisfiesPlanarEdgeBound(assumingSimpleGraph: Bool = false) -> Bool {
        let vertices = vertexCount
        guard vertices >= 3 else { return true }
        let maximum = PlanarityCore.maximumEdges(for: vertices)
        guard edgeCount > maximum else { return true }
        if assumingSimpleGraph { return false }
        return PlanarityCore.indexed(self, stoppingAbove: maximum).edgeCount <= maximum
    }
}
