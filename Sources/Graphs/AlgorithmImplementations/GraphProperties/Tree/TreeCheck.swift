// Counting discoveries proves coverage only when every discovery belongs to
// the graph. A directed check already verified each child while finding the
// root. Undirected searches use the saved listing before opening a new row.
@usableFromInline
enum TreeVertices<Vertex: Hashable> {
    case verified(Int)
    case listed(UniqueElements<Vertex>)

    @inlinable
    var count: Int {
        switch self {
            case .verified(let count): count
            case .listed(let vertices): vertices.count
        }
    }

    @inlinable
    func restricting<Search: TraversalConfigurable>(_ search: Search) -> Search where Search.Graph.VertexDescriptor == Vertex {
        guard case .listed(let vertices) = self else { return search }
        return search.allowing { _, neighbor in vertices.contains(neighbor) }
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    @inlinable
    func checkTree(
        observing: Bool,
        checked: (Int, Int) -> Void,
        mismatch: (Int, Int) -> Void,
        fromRoot: @escaping (VertexDescriptor, TreeVertices<VertexDescriptor>, MemoizedGraph<Self>?) -> Bool
    ) -> Bool {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return false }
        func accepts(_ expected: Int, _ actual: Int) -> Bool {
            guard !cancellation.hasRunOut else { return false }
            checked(expected, actual)
            guard !cancellation.hasRunOut else { return false }
            if actual != expected { mismatch(expected, actual) }
            return actual == expected
        }

        let search = TreeSearch(graph: self, fromRoot: fromRoot)
        if let listed = search as? any ListedTreeSearch {
            return listed.checkEdges(observing: observing, accepts: accepts)
        }

        // A filter can inspect and save a single-pass vertex list while checking symmetry.
        let undirected = isUndirected
        let listing = vertexIndex().descriptors
        guard !cancellation.hasRunOut else { return false }
        guard let first = listing.first else { return true }

        let expected = listing.count - 1
        let perEdge = undirected ? 2 : 1
        let limit = expected * perEdge
        let replay = memoized()
        var seen = 0
        for parent in listing {
            guard !cancellation.hasRunOut else { return false }
            var row: [EdgeDescriptor] = []
            for edge in cancellation.elements(outgoingEdges(of: parent)) {
                seen += 1
                if seen <= limit {
                    row.append(edge)
                } else if !observing {
                    return false
                }
            }
            guard !cancellation.hasRunOut else { return false }
            if seen <= limit { replay.cache.outgoing[parent] = .plain(row) }
        }
        guard accepts(expected, seen / perEdge), seen == limit else { return false }
        if undirected { return fromRoot(first, .listed(listing), replay) }
        let edges = listing.lazy.flatMap { replay.outgoingEdges(of: $0) }
        return search.directed(edges, listing: listing, count: listing.count, selection: replay)
    }
}

// Recover the concrete edge listing through a generic vertex-list client.
// The conditional conformance keeps edge descriptors and the traversal strongly typed.
@usableFromInline
struct TreeSearch<G: IncidenceGraph & VertexListGraph> where G.VertexDescriptor: Hashable {
    @usableFromInline let graph: G
    @usableFromInline let fromRoot: (G.VertexDescriptor, TreeVertices<G.VertexDescriptor>, MemoizedGraph<G>?) -> Bool

    @inlinable
    init(graph: G, fromRoot: @escaping (G.VertexDescriptor, TreeVertices<G.VertexDescriptor>, MemoizedGraph<G>?) -> Bool) {
        self.graph = graph
        self.fromRoot = fromRoot
    }

    // Each non-root needs one incoming edge. The root can follow all of its children.
    @inlinable
    func directed<S: Sequence>(
        _ edges: S,
        listing: UniqueElements<G.VertexDescriptor>?,
        count: Int,
        selection: MemoizedGraph<G>?
    ) -> Bool where S.Element == G.EdgeDescriptor {
        let cancellation = GraphCancellation(G.self)
        var children: Set<G.VertexDescriptor> = []
        for edge in edges {
            guard !cancellation.hasRunOut, let child = graph.destination(of: edge),
                !cancellation.hasRunOut, listing?.contains(child) != false, !cancellation.hasRunOut,
                children.insert(child).inserted, !cancellation.hasRunOut
            else { return false }
        }
        guard !cancellation.hasRunOut else { return false }
        func findRoot<V: Sequence>(_ input: V) -> G.VertexDescriptor? where V.Element == G.VertexDescriptor {
            for vertex in input {
                guard !cancellation.hasRunOut else { return nil }
                if !children.contains(vertex) { return vertex }
            }
            return nil
        }
        guard let root = listing.map(findRoot) ?? findRoot(graph.vertices()), !cancellation.hasRunOut else { return false }
        return fromRoot(root, .verified(count), selection)
    }
}

@usableFromInline
protocol ListedTreeSearch {
    func checkEdges(observing: Bool, accepts: (Int, Int) -> Bool) -> Bool
}

extension TreeSearch: ListedTreeSearch where G: EdgeListGraph {
    @inlinable
    func checkEdges(observing: Bool, accepts: (Int, Int) -> Bool) -> Bool {
        let cancellation = GraphCancellation(G.self)
        let selection = graph.selectionForTraversal
        // A filter inspecting opposite incidences saves the listing it walks.
        // Let it do that before counting vertices consumes a single-pass source.
        lazy var undirected = selection?.isUndirected ?? graph.isUndirected
        if !(G.self is any IndependentListCounts.Type) {
            _ = undirected
            guard !cancellation.hasRunOut else { return false }
        }
        let (listing, count) = graph.countedVertices()
        guard !cancellation.hasRunOut else { return false }
        guard count > 0 else { return true }

        let expected = count - 1
        // A stored count mismatch needs no incidence or orientation lookup.
        let actual: Int
        let buffered: [G.EdgeDescriptor]?
        if listing == nil || undirected {
            guard !cancellation.hasRunOut else { return false }
            actual = selection?.edgeCount ?? graph.edgeCount
            buffered = nil
        } else {
            guard !cancellation.hasRunOut else { return false }
            // Only a matching count needs replay. An observer still needs the exact
            // size of an oversized input, but no more descriptors need to be kept.
            var saved: [G.EdgeDescriptor] = []
            var seen = 0
            for edge in selection?.edges() ?? graph.edges() {
                guard !cancellation.hasRunOut else { return false }
                seen += 1
                if seen <= expected {
                    saved.append(edge)
                } else if !observing {
                    return false
                }
            }
            actual = seen
            buffered = saved
        }
        guard accepts(expected, actual) else { return false }
        if undirected {
            guard !cancellation.hasRunOut,
                let root = listing?.first ?? graph.vertices().first(where: { _ in true }),
                !cancellation.hasRunOut
            else { return false }
            return fromRoot(root, listing.map(TreeVertices.listed) ?? .verified(count), selection)
        }
        guard !cancellation.hasRunOut else { return false }
        if let buffered { return directed(buffered, listing: listing, count: count, selection: selection) }
        return directed(graph.edges(), listing: listing, count: count, selection: selection)
    }
}
