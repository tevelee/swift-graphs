import OrderedCollections

extension MultiSourceQueries where Base.VertexDescriptor: Hashable, Base.EdgeDescriptor: Equatable {
    /// Indexes the winning routes from one nearest-source search.
    ///
    /// Each tree starts at a settled origin and contains the vertices won by
    /// that origin. Roots and siblings follow settlement order. A search budget
    /// excludes unsettled vertices, even discovered ones. No visits give an empty forest.
    /// Supply finite, valid sources and bound searches on infinite graphs.
    ///
    /// - Returns: Nil on cancellation or when winning paths cannot share a forest.
    ///   For example, an origin-dependent policy can continue through a vertex
    ///   won by another origin. Use `search(using:).settledPaths()`
    ///   to retain such overlapping routes.
    /// - Complexity: The search plus O(R) expected work and space for R visits.
    @inlinable
    public func searchForest<A: MultiSourceSearchAlgorithm>(
        using algorithm: A
    ) -> IndexedRootedForest<Base>? where A.Graph == Base {
        let cancellation = GraphCancellation(Base.self)
        guard !cancellation.hasRunOut else { return nil }
        var rows: OrderedDictionary<Base.VertexDescriptor, TreeRows<Base.VertexDescriptor, Base.EdgeDescriptor>> = [:]
        var origins: [Base.VertexDescriptor: Base.VertexDescriptor] = [:]
        for visit in search(using: algorithm) {
            let vertex = visit.currentVertex
            let root = visit.origin
            guard !cancellation.hasRunOut, origins[vertex] == nil, !cancellation.hasRunOut else { return nil }
            if vertex == root {
                guard visit.settledPredecessor == nil else { return nil }
                rows[root] = TreeRows()
            } else {
                guard let edge = visit.settledPredecessor,
                    let parent = graph.predecessorSource(of: edge, endingAt: vertex, cancellation: cancellation),
                    origins[parent] == root, !cancellation.hasRunOut
                else { return nil }
                rows[root]?.append(from: parent, to: vertex, via: edge)
            }
            guard !cancellation.hasRunOut else { return nil }
            origins[vertex] = root
        }
        return graph.indexedForest(rows)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Equatable {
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
