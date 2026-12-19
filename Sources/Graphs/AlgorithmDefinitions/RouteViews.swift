/// A shared reverse search. Each lookup advances just far enough to settle its start.
/// Keep the graph stable and use traversal rules that depend only on the current edge.
/// Concurrent readers must synchronize access.
public struct FlowField<Search: SettledSearch> {
    /// Vertex in the original graph.
    public typealias Vertex = Search.Element.Vertex
    let routes: SettledPaths<Search>
    let next: (Search.Element.Edge) -> Vertex?

    /// One edge toward a nearest destination, or nil at a destination or outside the field.
    public func nextStep(from start: Vertex) -> Vertex? {
        routes.predecessorEdge(of: start).flatMap(next)
    }

    /// The winning destination, using the underlying strategy's tie order.
    public func destination(from start: Vertex) -> Vertex? { routes.origin(of: start) }

    /// Minimum cost to any destination reached within the search budget.
    public func distance(from start: Vertex) -> Search.Element.SettledDistance? { routes[start] }
}

extension BidirectionalGraph {
    /// Shares a multi-source search across agents. The strategy runs on the reversed
    /// graph and receives the original edge descriptors. Use path-independent costs.
    public func flowField<A: MultiSourceSearchAlgorithm>(
        toward destinations: some Sequence<VertexDescriptor>,
        using strategy: A
    ) -> FlowField<MultiSourceVisits<A.SearchSequence, A.Distance>> where A.Graph == ReversedGraphView<Self> {
        let routes = ReversedGraphView(base: self).search(fromAnyOf: destinations, using: strategy).settledPaths()
        return FlowField(routes: routes, next: destination(of:))
    }
}

extension ShortestPathsWithAllPredecessors where Edge: Hashable {
    /// Restricts the unchanged graph to saved optimal predecessors leading to this destination.
    /// Returns nil for incomplete results, an unreachable target, or a predecessor edge
    /// that cannot be resolved as incoming to its recorded vertex. Runs in linear time
    /// in the visited region without enumerating paths. Zero-cost cycles remain
    /// visible except at the source, which has no saved incoming edges. The view
    /// may include edges that occur only on walks with repeated vertices.
    ///
    /// Built-in searches keep the vertex listing and single-pass outgoing rows
    /// available to this view. When an undirected view shares a single-pass
    /// input between directions, the result also preserves its incoming order.
    /// For manually constructed results the original graph must supply those inputs.
    public func predecessorSubgraph<G: IncidenceGraph<Vertex, Edge>>(to destination: Vertex, in graph: G) -> FilteredGraphView<G>? {
        guard isComplete, case .finite = distances[destination] else { return nil }
        var vertices: Set<Vertex> = [destination]
        var edges = Set<Edge>()
        let cancellation = GraphCancellation(G.self)
        var pending = [destination]
        while let vertex = pending.popLast() {
            if cancellation.hasRunOut { return nil }
            for edge in predecessors[vertex] ?? [] {
                guard let parent = graph.predecessorSource(of: edge, endingAt: vertex, cancellation: cancellation) else { return nil }
                edges.insert(edge)
                if vertices.insert(parent).inserted { pending.append(parent) }
            }
        }
        guard vertices.contains(source) else { return nil }
        var view = FilteredGraphView(base: graph, includeVertex: vertices.contains, includeEdge: edges.contains)
        if let listing {
            let inputs = FilteredGraphView<G>.Inputs()
            inputs.vertices = listing
            if let selectedIncidences {
                inputs.edges = selectedIncidences
                inputs.visitSelection = { policy, visit in policy.forEach(selectedIncidences, visit) }
            }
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
                // A selection may enumerate edges by reopening its rows. Project
                // the saved orientations in vertex order unless a sort intervened.
                if inputs.paired != nil, selectedIncidences == nil, incoming != nil || G.self is any SelectedRowListing.Type {
                    inputs.visitSelection = { policy, visit in
                        for vertex in listing {
                            guard !policy.hasRunOut else { return }
                            guard let row = outgoing[vertex] else { continue }
                            for edge in row {
                                guard !policy.hasRunOut else { return }
                                visit(edge)
                            }
                        }
                    }
                }
            }
            view.inputs = inputs
        }
        return view
    }

    private func reverseOrientation<G: PairedIncidenceSource>(_ type: G.Type) -> ((Edge) -> Edge)? {
        let opposite: (G.EdgeDescriptor) -> G.EdgeDescriptor = { $0.opposite }
        return (opposite as Any) as? (Edge) -> Edge
    }
}
