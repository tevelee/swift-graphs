#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Finds a few edges whose removal leaves no cycle.
        ///
        /// Use it to untangle modules that import each other, or to sort a graph with a few mistakes in it.
        ///
        /// ```swift
        /// let cut = Set(modules.edgesBreakingCycles())
        /// let layers = modules.filterEdges { !cut.contains($0) }.topologicalGenerations()
        /// ```
        ///
        /// Every edge in the result is needed: putting any one back creates a cycle. Where up to 12 vertices reach each other, no
        /// smaller result exists. Finding the smallest one is impractical for larger groups, so they get a good one.
        ///
        /// Reads the vertex listing and each outgoing row once. Retaining candidate incidences
        /// in their original order takes O(V + E) extra space.
        ///
        /// - Precondition: The graph is directed. For an undirected graph, keep the edges of a `minimumSpanningForest(weight:)`.
        /// - Returns: The edges to remove, in outgoing order. It includes every loop, and all parallel edges between two vertices.
        @inlinable
        public func edgesBreakingCycles() -> [EdgeDescriptor] {
            edgesBreakingCycles(weight: .unit)
        }

        /// Finds cheap edges whose removal leaves no cycle.
        ///
        /// The weight says how much you would like to keep an edge, such as the number of places that use an import.
        ///
        /// ```swift
        /// let cut = imports.edgesBreakingCycles(weight: .value)
        /// ```
        ///
        /// Every edge in the result is needed: putting any one back creates a cycle. Where up to 12 vertices reach each other, no
        /// cheaper result exists. Finding the cheapest one is impractical for larger groups, so they get a good one.
        ///
        /// Reads the vertex listing and each outgoing row once. Retaining candidate incidences
        /// in their original order takes O(V + E) extra space.
        ///
        /// - Parameter weight: The cost of removing each edge. Mark weights of a signed type with ``CostDefinition/nonnegative(_:)``.
        /// - Precondition: The graph is directed. For an undirected graph, keep the edges of a `minimumSpanningForest(weight:)`.
        /// - Returns: The edges to remove, in outgoing order. It includes every loop, and all parallel edges between two vertices.
        @inlinable
        public func edgesBreakingCycles<Weight: NonnegativeWeight>(weight: CostDefinition<Self, Weight>) -> [EdgeDescriptor] {
            precondition(!isUndirected, "This finds directed cycles. For an undirected graph, keep the edges of a 'minimumSpanningForest(weight:)'.")
            return cycleBreakingEdges(weight: weight)
        }
    }
#endif
