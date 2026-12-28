// Build preorder only over selected edges. In particular, never expand a
// discovery on the frontier and never rescan the original graph for a saved row.
@usableFromInline
struct TreeRows<Vertex: Hashable, Edge> {
    @usableFromInline var children: [Vertex: [(Vertex, Edge)]] = [:]
    @usableFromInline var count = 0

    @inlinable init() {}

    @inlinable
    mutating func append(from parent: Vertex, to child: Vertex, via edge: Edge) {
        children[parent, default: []].append((child, edge))
        count += 1
    }
}

extension IndexedRootedTree where EdgeDescriptor: Equatable {
    /// Indexes a selection of parent-to-child edges without listing vertices or opening outgoing rows.
    ///
    /// Supply a valid root and live edge descriptors from the same graph. The selected
    /// edges must form a single tree directed away from the root. A child's edges may
    /// precede its own parent edge. Siblings follow their order in `edges`. An empty
    /// sequence gives a tree containing just the root.
    ///
    /// The graph supplies both endpoints of each edge. Graphs that read endpoints
    /// directly from descriptors cannot check whether an edge belongs to the graph.
    ///
    /// - Returns: Nil for a missing endpoint, an invalid tree or cancellation.
    /// - Complexity: One pass over the selection. For E selected edges, expected O(E + 1)
    ///   time and space assuming constant-time endpoint and hash table operations.
    @inlinable
    public init?(root: VertexDescriptor, edges: some Sequence<EdgeDescriptor>, in graph: Base) {
        let cancellation = GraphCancellation(Base.self)
        var rows = TreeRows<VertexDescriptor, EdgeDescriptor>()
        for edge in cancellation.elements(edges) {
            guard let parent = graph.source(of: edge), !cancellation.hasRunOut,
                let child = graph.destination(of: edge), !cancellation.hasRunOut
            else { return nil }
            rows.append(from: parent, to: child, via: edge)
        }
        self.init(base: graph, root: root, rows: rows)
    }

    @inlinable
    init?(base: Base, root: VertexDescriptor, rows: TreeRows<VertexDescriptor, EdgeDescriptor>) {
        self.init(base: base, root: root, component: rows, matches: sameTreeEdge)
        guard edgeCount == rows.count else { return nil }
    }
}

extension IndexedRootedTree {
    // A forest shares the same child table across its disjoint components.
    @inlinable
    init?(
        base: Base,
        root: VertexDescriptor,
        component rows: TreeRows<VertexDescriptor, EdgeDescriptor>,
        matches: (@Sendable (EdgeDescriptor, EdgeDescriptor) -> Bool)? = nil
    ) {
        let cancellation = GraphCancellation(Base.self)
        guard !cancellation.hasRunOut else { return nil }
        var storage = TreeStorage<VertexDescriptor, EdgeDescriptor>(root: root)
        storage.matches = matches
        var parent = 0
        while true {
            guard !cancellation.hasRunOut else { return nil }
            let offset = storage.nodes[parent].children.count
            let vertex = storage.order[parent]
            let row = rows.children[vertex]
            guard !cancellation.hasRunOut else { return nil }
            if let row, offset < row.count {
                let (child, edge) = row[offset]
                guard storage.positions[child] == nil, !cancellation.hasRunOut else { return nil }
                storage.append(child, via: edge, to: parent)
                parent = storage.order.count - 1
            } else {
                storage.nodes[parent].end = storage.order.count
                if parent == 0 { break }
                parent = storage.nodes[parent].parent
            }
        }
        self.init(base: base, storage: storage, bounds: storage.order.indices)
    }
}

// A function reference avoids capturing a potentially actor-isolated
// Equatable conformance in the sendable tree storage.
@Sendable
@inlinable
func sameTreeEdge<Edge: Equatable>(_ first: Edge, _ second: Edge) -> Bool {
    first == second
}
