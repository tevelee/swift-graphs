/// A shared reverse search. Each lookup advances just far enough to settle its start.
/// Keep the graph stable and use traversal rules that depend only on the current edge.
/// Copies advance the same search. Keep the field in one task or on one actor
/// and share completed distances or paths when their contents are sendable.
public struct FlowField<Search: SettledSearch> {
    /// Vertex in the original graph.
    public typealias Vertex = Search.Element.Vertex
    @usableFromInline let routes: SettledPaths<Search>
    @usableFromInline let next: (Search.Element.Edge) -> Vertex?

    @inlinable
    init(routes: SettledPaths<Search>, next: @escaping (Search.Element.Edge) -> Vertex?) {
        self.routes = routes
        self.next = next
    }

    /// The original edge chosen for the next step toward a nearest destination.
    /// Use it to distinguish parallel edges with the same endpoints. Returns nil at a
    /// destination or outside the field. All queries share the same reverse search.
    @inlinable
    public func nextEdge(from start: Vertex) -> Search.Element.Edge? {
        routes.predecessorEdge(of: start)
    }

    /// The next vertex toward a nearest destination, or nil at a destination or outside the field.
    /// If the final endpoint lookup cancels the task on a cancellable graph,
    /// this returns nil and keeps the settled distances for subsequent queries.
    @inlinable
    public func nextStep(from start: Vertex) -> Vertex? {
        nextEdge(from: start).flatMap(next)
    }

    /// The route from this start to its winning destination, in the original graph's direction.
    /// The route uses the same edges as the shared reverse search. At a destination it
    /// contains just that vertex. Returns nil outside the field or on cancellation
    /// when the graph checks for it.
    /// - Complexity: After the start settles, O(k) time and space for a route of k edges.
    @inlinable
    public func path(from start: Vertex) -> GraphPath<Vertex, Search.Element.Edge>? {
        routes.path(to: start, in: routes.search.searchedGraph, reversed: true)
    }

    /// The winning destination, using the underlying strategy's tie order.
    @inlinable
    public func destination(from start: Vertex) -> Vertex? { routes.origin(of: start) }

    /// Minimum cost to any destination reached within the search budget.
    @inlinable
    public func distance(from start: Vertex) -> Search.Element.SettledDistance? { routes[start] }
}

extension FlowField: PropertyMap {
    /// Reads the minimum cost to a nearest destination, just like ``distance(from:)``.
    /// Each new start can advance the shared reverse search. A lookup inside a
    /// search observer returns nil for a start that has yet to settle.
    /// If the search stops before settling the start, the result is nil.
    /// An unreachable start can exhaust a finite search or run forever on an infinite graph.
    @inlinable
    public subscript(start: Vertex) -> Search.Element.SettledDistance? { distance(from: start) }
}

extension FlowField: ConditionalMemoization {
    @usableFromInline var canMemoize: (() -> Bool)? { routes.canMemoize }
}

extension BidirectionalGraph where VertexDescriptor: Hashable {
    /// Shares a reverse breadth-first search for the nearest destination by hop count.
    ///
    /// The finite destination sequence is saved once. Looking up a start advances
    /// the search on demand. Pass an explicit strategy to account for edge costs.
    @inlinable
    public func flowField(
        toward destinations: some Sequence<VertexDescriptor>
    ) -> FlowField<MultiSourceVisits<BreadthFirstSearchVisits<ReversedGraphView<Self>>, Int>> {
        flowField(toward: destinations, using: .bfs())
    }
}

extension BidirectionalGraph {
    /// Shares a multi-source search across agents. The strategy runs on the reversed
    /// graph and receives the original edge descriptors. Use path-independent costs.
    @inlinable
    public func flowField<A: MultiSourceSearchAlgorithm>(
        toward destinations: some Sequence<VertexDescriptor>,
        using strategy: A
    ) -> FlowField<MultiSourceVisits<A.SearchSequence, A.Distance>> where A.Graph == ReversedGraphView<Self> {
        let routes = ReversedGraphView(base: self).search(fromAnyOf: destinations, using: strategy).settledPaths()
        return FlowField(routes: routes, next: { self.indexedValue(self.destination(of: $0), or: nil) })
    }
}

extension ShortestPathsWithAllPredecessors where Edge: Hashable {
    /// Restricts the unchanged graph to saved optimal predecessors leading to this destination.
    /// Returns nil for incomplete results, an unreachable target, or a predecessor edge
    /// that cannot be resolved as incoming to its recorded vertex. Cancellation
    /// through a cancellable graph also returns nil. Construction takes linear time
    /// in the visited region and checks each saved predecessor edge there once
    /// without enumerating paths. Zero-cost cycles remain
    /// visible except at the source, which has no saved incoming edges. The view
    /// may include edges that occur only on walks with repeated vertices.
    ///
    /// Built-in searches keep the vertex listing and single-pass outgoing rows
    /// available to this view. When an undirected view shares a single-pass
    /// input between directions, the result also preserves its incoming order.
    /// For manually constructed results the original graph must supply those inputs.
    @inlinable
    public func predecessorSubgraph<G: IncidenceGraph<Vertex, Edge>>(to destination: Vertex, in graph: G) -> FilteredGraphView<G>? {
        let cancellation = GraphCancellation(G.self)
        guard isComplete, !cancellation.hasRunOut, case .finite = distances[destination], !cancellation.hasRunOut else { return nil }
        var vertices: Set<Vertex> = [destination]
        var edges = Set<Edge>()
        var pending = [destination]
        while let vertex = pending.popLast() {
            if cancellation.hasRunOut { return nil }
            for edge in predecessors[vertex] ?? [] {
                guard let parent = graph.predecessorSource(of: edge, endingAt: vertex, cancellation: cancellation) else { return nil }
                edges.insert(edge)
                guard !cancellation.hasRunOut else { return nil }
                if vertices.insert(parent).inserted { pending.append(parent) }
            }
        }
        guard cancellation.checkedRead(vertices.contains(source)) == true else { return nil }
        var view = FilteredGraphView(base: graph, includeVertex: vertices.contains, includeEdge: edges.contains)
        view.inputs = savedInputs(for: G.self, cancellation: cancellation)
        return view
    }

    /// The rows that the search already read, for a graph that might not supply them again.
    @usableFromInline
    func savedInputs<G: IncidenceGraph<Vertex, Edge>>(for _: G.Type, cancellation: GraphCancellation) -> FilteredGraphView<G>.Inputs? {
        guard let listing else { return nil }
        let inputs = FilteredGraphView<G>.Inputs()
        inputs.vertices = listing
        if let outgoing {
            let read = { (vertex: Vertex) in (outgoing[vertex] ?? []).lazy.map(unchangedIncidence) }
            if let incoming {
                inputs.paired = .init(
                    outgoing: { vertex, _ in read(vertex) },
                    incoming: { vertex, _ in (incoming[vertex] ?? []).lazy.map(unchangedIncidence) }
                )
            } else if let type = G.self as? any PairedIncidenceSource.Type, type.canFlipSavedRows, let opposite = reverseOrientation(type) {
                inputs.paired = .init(
                    opposite: opposite,
                    outgoing: { vertex, _ in read(vertex) },
                    incoming: { vertex, _ in (outgoing[vertex] ?? []).lazy.map(opposite) }
                )
            } else {
                inputs.row = read
            }
            // Enumeration follows the original rows, even when a later
            // search sorts or filters this view again. Ordinary selections
            // share the arrays already retained for traversal.
            if selectedIncidences != nil || incoming != nil || G.self is any SelectedRowListing.Type {
                let original = selectedIncidences ?? outgoing
                inputs.useSelection(listing, rows: original, separateListing: selectedIncidences != nil, cancellation: cancellation)
            }
        }
        return inputs
    }

    private func reverseOrientation<G: PairedIncidenceSource>(_ type: G.Type) -> ((Edge) -> Edge)? {
        let opposite: (G.EdgeDescriptor) -> G.EdgeDescriptor = { $0.opposite }
        return (opposite as Any) as? (Edge) -> Edge
    }
}
