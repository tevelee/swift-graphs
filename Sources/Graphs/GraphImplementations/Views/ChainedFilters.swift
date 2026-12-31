extension FilteredGraphView {
    /// Combines vertex predicates while keeping the original base graph.
    @inlinable
    public func filterVertices(where predicate: @escaping (VertexDescriptor) -> Bool) -> FilteredGraphView<Base> {
        var view = FilteredGraphView(
            base: base,
            includeVertex: filtersOnlyEdges && !cancellation.enabled ? predicate : appending(predicate, to: includeVertex),
            includeEdge: includeEdge
        )
        view.checkEndpoints(using: cancellation)
        if !cancellation.enabled { view.checkedChain = { checkingPredicates().filterVertices(where: predicate) } }
        view.filtersEdges = filtersEdges
        view.retainedEndpoints = retainedEndpoints
        if retainedEndpoints != nil {
            let rule = Self.endpointRule(in: base, cancellation: cancellation, matching: predicate)
            view.remainingVertexRule = remainingVertexRule.map { appending(rule, to: $0) } ?? rule
        }
        view.inputs = inputs
        return view
    }

    /// Tests only edges visible in this view and keeps the original base graph.
    @inlinable
    public func filterEdges(where predicate: @escaping (EdgeDescriptor) -> Bool) -> FilteredGraphView<Base> {
        var view = chaining(vertices: nil, edges: predicate)
        view.filtersOnlyEdges = filtersOnlyEdges
        if filtersOnlyEdges { view.includeEndpoint = view.includeVertex }
        return view
    }

    /// Applies additional predicates while keeping the original base graph.
    ///
    /// Pass `nil` for `edges` to add only a vertex restriction. Previously
    /// excluded incidences stay hidden. For a single rule, use
    /// `filterVertices(where:)` or `filterEdges(where:)`.
    ///
    /// - Parameters:
    ///   - includeVertex: Additional vertex predicate (combined with existing)
    ///   - includeEdge: Additional predicate evaluated only on edges visible in this view.
    /// - Returns: A `FilteredGraphView` with combined filtering
    @inlinable
    public func filter(
        vertices includeVertex: @escaping (VertexDescriptor) -> Bool,
        edges includeEdge: ((EdgeDescriptor) -> Bool)?
    ) -> FilteredGraphView<Base> {
        guard let includeEdge else { return filterVertices(where: includeVertex) }
        return chaining(vertices: includeVertex, edges: includeEdge)
    }

    @inlinable
    func appending(
        _ predicate: @escaping (VertexDescriptor) -> Bool,
        to previous: @escaping (VertexDescriptor) -> Bool
    ) -> (VertexDescriptor) -> Bool {
        { [cancellation] in previous($0) && !cancellation.hasRunOut && predicate($0) }
    }

    @inlinable
    func chaining(
        vertices: ((VertexDescriptor) -> Bool)?,
        edges: @escaping (EdgeDescriptor) -> Bool
    ) -> FilteredGraphView<Base> {
        func retained(_ edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
            guard let pair = visibleEndpoints(of: edge), edges(edge), !cancellation.hasRunOut else { return nil }
            return pair
        }
        let combined = vertices.map { appending($0, to: includeVertex) } ?? includeVertex
        var view = FilteredGraphView(base: base, includeVertex: combined, includeEdge: { retained($0) != nil })
        view.checkEndpoints(using: cancellation)
        if !cancellation.enabled { view.checkedChain = { checkingPredicates().chaining(vertices: vertices, edges: edges) } }
        view.remainingVertexRule = vertices.map { Self.endpointRule(in: base, cancellation: cancellation, matching: $0) }
        view.retainedEndpoints = retained
        view.inputs = inputs
        return view
    }
}
