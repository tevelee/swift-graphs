extension IncidenceGraph {
    /// Keeps vertices and edges that pass the supplied predicates.
    ///
    /// Passing `nil` for `includeEdge` preserves both incidences of an undirected edge
    /// whenever both endpoints pass, even without a vertex list or edge list.
    /// For a single rule, use `filterVertices(where:)` or `filterEdges(where:)`.
    ///
    /// - Parameters:
    ///   - includeVertex: Predicate to determine which vertices to include
    ///   - includeEdge: Predicate to determine which edges to include
    /// - Returns: A `FilteredGraphView` with the specified filtering applied
    @inlinable
    public func filtered(
        includeVertex: @escaping (VertexDescriptor) -> Bool,
        includeEdge: ((EdgeDescriptor) -> Bool)?
    ) -> FilteredGraphView<Self> {
        guard let includeEdge else { return filterVertices(where: includeVertex) }
        return FilteredGraphView(base: self, includeVertex: includeVertex, includeEdge: includeEdge)
    }

    /// Returns a view containing only vertices that satisfy the given predicate.
    /// Both incidences of an undirected edge survive when both endpoints pass,
    /// even when the graph has no vertex list or edge list.
    ///
    /// - Parameter predicate: The condition that vertices must satisfy
    /// - Returns: A `FilteredGraphView` with only the specified vertices
    @inlinable
    public func filterVertices(where predicate: @escaping (VertexDescriptor) -> Bool) -> FilteredGraphView<Self> {
        var view = FilteredGraphView(base: self, includeVertex: predicate, includeEdge: { _ in true })
        view.filtersEdges = false
        return view
    }

    /// Returns a view containing only edges that satisfy the given predicate.
    ///
    /// - Parameter predicate: The condition that edges must satisfy
    /// - Returns: A `FilteredGraphView` with only the specified edges
    @inlinable
    public func filterEdges(where predicate: @escaping (EdgeDescriptor) -> Bool) -> FilteredGraphView<Self> {
        var view = filtered(includeVertex: { _ in true }, includeEdge: predicate)
        view.filtersOnlyEdges = true
        view.includeEndpoint = view.includeVertex
        view.remainingVertexRule = view.selection.readPair == nil ? view.includeVertex : nil
        return view
    }
}
