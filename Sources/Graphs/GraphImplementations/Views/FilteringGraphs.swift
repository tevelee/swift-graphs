extension IncidenceGraph {
    /// Returns a filtered view of this graph based on vertex and edge predicates.
    ///
    /// - Parameters:
    ///   - includeVertex: Predicate to determine which vertices to include
    ///   - includeEdge: Predicate to determine which edges to include
    /// - Returns: A `FilteredGraphView` with the specified filtering applied
    @inlinable
    public func filtered(
        includeVertex: @escaping (VertexDescriptor) -> Bool = { _ in true },
        includeEdge: @escaping (EdgeDescriptor) -> Bool = { _ in true }
    ) -> FilteredGraphView<Self> {
        FilteredGraphView(base: self, includeVertex: includeVertex, includeEdge: includeEdge)
    }

    /// Returns a view containing only vertices that satisfy the given predicate.
    /// Both incidences of an undirected edge survive when both endpoints pass,
    /// even when the graph has no vertex list or edge list.
    ///
    /// - Parameter predicate: The condition that vertices must satisfy
    /// - Returns: A `FilteredGraphView` with only the specified vertices
    @inlinable
    public func filterVertices(where predicate: @escaping (VertexDescriptor) -> Bool) -> FilteredGraphView<Self> {
        var view = filtered(includeVertex: predicate)
        view.filtersEdges = false
        return view
    }

    /// Returns a view containing only edges that satisfy the given predicate.
    ///
    /// - Parameter predicate: The condition that edges must satisfy
    /// - Returns: A `FilteredGraphView` with only the specified edges
    @inlinable
    public func filterEdges(where predicate: @escaping (EdgeDescriptor) -> Bool) -> FilteredGraphView<Self> {
        var view = filtered(includeEdge: predicate)
        view.filtersOnlyEdges = true
        view.includeEndpoint = view.includeVertex
        view.remainingVertexRule = view.selection.readPair == nil ? view.includeVertex : nil
        return view
    }
}
