import OrderedCollections

extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Equatable {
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
    public func searchForest<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        using algorithm: A
    ) -> IndexedRootedForest<Self>? where A.Graph == Self {
        var rows: OrderedDictionary<VertexDescriptor, TreeRows<VertexDescriptor, EdgeDescriptor>> = [:]
        var origins: [VertexDescriptor: VertexDescriptor] = [:]
        for visit in search(fromAnyOf: sources, using: algorithm) {
            let vertex = visit.currentVertex
            let root = visit.origin
            guard !hasRunOut, origins[vertex] == nil else { return nil }
            if vertex == root {
                guard visit.settledPredecessor == nil else { return nil }
                rows[root] = TreeRows()
            } else {
                guard let edge = visit.settledPredecessor, destination(of: edge) == vertex,
                    let parent = source(of: edge), origins[parent] == root
                else { return nil }
                rows[root]?.append(from: parent, to: vertex, via: edge)
            }
            origins[vertex] = root
        }

        var trees: [IndexedRootedTree<Self>] = []
        for (root, component) in rows {
            guard let tree = IndexedRootedTree(base: self, root: root, rows: component) else { return nil }
            trees.append(tree)
        }
        return IndexedRootedForest(base: self, trees: trees)
    }
}
