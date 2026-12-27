#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Pairs two factors so you can choose how a step moves through them.
        ///
        /// For example, `rows.products(with: columns).cartesian()` moves along one
        /// coordinate at a time. Choose `strong()` to allow diagonal steps too.
        ///
        /// - Complexity: O(1). Neither graph is read until you choose a product.
        @inlinable
        public func products<Other: IncidenceGraph>(with other: Other) -> GraphProducts<Self, Other>
        where Other.VertexDescriptor: Hashable {
            GraphProducts(left: self, right: other)
        }
    }

    /// The two factors of a graph product, in vertex descriptor order.
    ///
    /// Each choice creates a new view. The views share the supplied graphs,
    /// so use replayable factors when comparing products on the same input.
    public struct GraphProducts<Left: IncidenceGraph, Right: IncidenceGraph>
    where Left.VertexDescriptor: Hashable, Right.VertexDescriptor: Hashable {
        @usableFromInline let left: Left
        @usableFromInline let right: Right

        @inlinable
        init(left: Left, right: Right) {
            self.left = left
            self.right = right
        }

        /// Moves along one factor edge while the other coordinate stays fixed.
        /// - Complexity: O(1) to create the view.
        @inlinable
        public consuming func cartesian() -> CartesianProductGraph<Left, Right> {
            CartesianProductGraph(left: left, right: right)
        }

        /// Moves along an edge in each factor at the same time.
        /// - Complexity: O(1) to create the view.
        @inlinable
        public consuming func tensor() -> TensorProductGraph<Left, Right> {
            TensorProductGraph(left: left, right: right)
        }

        /// Moves in either factor or both together. Parallel edges and loops retain their multiplicity.
        /// - Complexity: O(1) to create the view.
        @inlinable
        public consuming func strong() -> StrongProductGraph<Left, Right> {
            StrongProductGraph(left: left, right: right)
        }

        /// Replaces each left vertex with a copy of the right graph.
        /// A left edge connects every vertex of one copy to every vertex of the next.
        /// - Complexity: O(V) time and space to save the V vertices of the right graph.
        @inlinable
        public consuming func lexicographic() -> LexicographicProductGraph<Left, Right> where Right: VertexListGraph {
            LexicographicProductGraph(left: left, right: right)
        }
    }

    extension GraphProducts: Sendable where Left: Sendable, Right: Sendable {}
#endif
