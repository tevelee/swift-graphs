#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    extension PlanarPropertyAlgorithm {
        /// Creates an Euler formula-based planar property algorithm.
        ///
        /// - Returns: A new Euler formula-based planar property algorithm
        @inlinable
        public static func eulerFormula<Graph>() -> Self where Self == EulerFormulaPlanarProperty<Graph> {
            .init()
        }
    }

    extension EulerFormulaPlanarProperty: PlanarPropertyAlgorithm {}

    extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
        /// Tests Euler’s necessary edge bound on the underlying simple undirected graph.
        ///
        /// A random-access edge list that fits the bound needs no endpoint lookups. Otherwise this
        /// examines distinct non-loop edges until a violation is proved or the edges run out.
        ///
        /// - Parameter assumingSimpleGraph: Pass `true` when `vertexCount` counts distinct vertices
        ///   and each edge represents a distinct unordered pair of different vertices. This reads
        ///   only the vertex and edge counts. The default counts a repeated vertex once.
        /// - Returns: `false` if the edge count proves nonplanarity. A result of `true` leaves planarity undecided.
        @inlinable
        public func satisfiesPlanarEdgeBound(assumingSimpleGraph: Bool = false) -> Bool {
            guard !hasRunOut else { return false }
            if assumingSimpleGraph {
                let vertices = vertexCount
                guard !hasRunOut else { return false }
                let fits = vertices < 3 || edgeCount <= PlanarityCore.maximumEdges(for: vertices)
                return fits && !hasRunOut
            }
            let input = PlanarityCore.Input(self)
            guard input.count >= 5 else { return !hasRunOut }
            let maximum = PlanarityCore.maximumEdges(for: input.count)
            guard let simple = input.projection(minimumEdges: maximum + 1, stoppingAbove: maximum) else { return !hasRunOut }
            return simple.edgeCount <= maximum
        }
    }
#endif
