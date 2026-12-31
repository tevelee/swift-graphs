import OrderedCollections

extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Equatable {
    /// Groups vertices by their nearest source in hops, ignoring edge weights.
    ///
    /// Each distinct source starts one tree. Empty input gives an empty forest.
    /// Use finite sources on a finite graph. Cancellation returns nil.
    @inlinable
    public func searchForest(fromAnyOf sources: some Sequence<VertexDescriptor>) -> IndexedRootedForest<Self>? {
        searchForest(fromAnyOf: sources, using: .bfs())
    }

    /// Indexes the winning routes from one nearest-source search.
    ///
    /// Each tree starts at a settled origin and contains the vertices won by
    /// that origin. Roots and siblings follow settlement order. A search budget
    /// excludes unsettled vertices, even discovered ones. No visits give an empty forest.
    /// Supply finite, valid sources and bound searches on infinite graphs.
    ///
    /// - Returns: Nil on cancellation or when winning paths cannot share a forest.
    ///   For example, an origin-dependent policy can continue through a vertex
    ///   won by another origin. Use `search(fromAnyOf:using:).settledPaths()`
    ///   to retain such overlapping routes.
    /// - Complexity: The search plus O(R) expected work and space for R visits.
    @inlinable
    public func searchForest<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        using algorithm: A
    ) -> IndexedRootedForest<Self>? where A.Graph == Self {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return nil }
        var rows: OrderedDictionary<VertexDescriptor, TreeRows<VertexDescriptor, EdgeDescriptor>> = [:]
        var origins: [VertexDescriptor: VertexDescriptor] = [:]
        for visit in search(fromAnyOf: sources, using: algorithm) {
            let vertex = visit.currentVertex
            let root = visit.origin
            guard !cancellation.hasRunOut, origins[vertex] == nil, !cancellation.hasRunOut else { return nil }
            if vertex == root {
                guard visit.settledPredecessor == nil else { return nil }
                rows[root] = TreeRows()
            } else {
                guard let edge = visit.settledPredecessor,
                    let parent = predecessorSource(of: edge, endingAt: vertex, cancellation: cancellation),
                    origins[parent] == root, !cancellation.hasRunOut
                else { return nil }
                rows[root]?.append(from: parent, to: vertex, via: edge)
            }
            guard !cancellation.hasRunOut else { return nil }
            origins[vertex] = root
        }
        return indexedForest(rows)
    }

    // Clients specialize the search above. Indexing its trees stays shared.
    @usableFromInline
    func indexedForest(
        _ rows: OrderedDictionary<VertexDescriptor, TreeRows<VertexDescriptor, EdgeDescriptor>>
    ) -> IndexedRootedForest<Self>? {
        var trees: [IndexedRootedTree<Self>] = []
        for (root, component) in rows {
            guard let tree = IndexedRootedTree(base: self, root: root, rows: component) else { return nil }
            trees.append(tree)
        }
        return IndexedRootedForest(base: self, trees: trees)
    }
}
