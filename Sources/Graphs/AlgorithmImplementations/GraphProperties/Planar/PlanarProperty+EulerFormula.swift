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

    extension VertexListGraph where Self: IncidenceGraph, VertexDescriptor: Hashable {
        /// Tests Euler’s necessary edge bound on the underlying simple undirected graph.
        ///
        /// Counts each vertex once, including isolated vertices. Without an edge list,
        /// reads outgoing rows until a violation is proved or the rows run out.
        /// Ignores loops and counts each unordered pair of distinct endpoints once.
        /// A random-access edge list that fits the bound needs no endpoint lookups.
        /// - Returns: `false` if the edge count proves nonplanarity. A result of `true` leaves planarity undecided.
        @inlinable
        public func satisfiesPlanarEdgeBound() -> Bool {
            guard !hasRunOut else { return false }
            let input = PlanarityCore.Input(self)
            guard input.count >= 5 else { return !hasRunOut }
            let maximum = PlanarityCore.maximumEdges(for: input.count)
            guard maximum < Int.max else { return !hasRunOut }
            guard let simple = PlanarityCore.projection(input, minimumEdges: maximum + 1, stoppingAbove: maximum) else { return !hasRunOut }
            return simple.edgeCount <= maximum
        }
    }

    extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
        /// Tests Euler’s necessary edge bound, optionally using only the vertex and edge counts.
        ///
        /// - Parameter assumingSimpleGraph: Pass `true` when `vertexCount` counts distinct vertices
        ///   and each edge represents a distinct unordered pair of different vertices.
        ///   Pass `false` for the same check as `satisfiesPlanarEdgeBound()`.
        /// - Returns: `false` if the edge count proves nonplanarity. A result of `true` leaves planarity undecided.
        @inlinable
        public func satisfiesPlanarEdgeBound(assumingSimpleGraph: Bool) -> Bool {
            guard assumingSimpleGraph else { return satisfiesPlanarEdgeBound() }
            guard !hasRunOut else { return false }
            let vertices = vertexCount
            guard !hasRunOut else { return false }
            let fits = vertices < 3 || edgeCount <= PlanarityCore.maximumEdges(for: vertices)
            return fits && !hasRunOut
        }
    }
#endif
