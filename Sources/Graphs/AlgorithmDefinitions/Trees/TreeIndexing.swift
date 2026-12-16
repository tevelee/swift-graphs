extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
    /// Orients a whole tree away from `root` and indexes its descendants.
    ///
    /// An undirected tree admits any vertex as root. In a directed graph the
    /// edges must already lead away from the requested root. To select a
    /// spanning tree first, restrict the graph to the chosen edges.
    ///
    /// - Returns: A tree covering every vertex, or nil if the graph is empty,
    ///   the root is absent, any vertex is unreachable, the graph has an extra
    ///   edge, or the traversal was interrupted.
    /// - Complexity: O(V + E) expected time and O(V) additional space.
    public func rooted(at root: VertexDescriptor) -> IndexedRootedTree<Self>? {
        guard !hasRunOut else { return nil }
        let count = vertexCount
        guard count > 0, edgeCount == count - 1, vertices().contains(root), !hasRunOut else { return nil }
        let tree = IndexedRootedTree(indexing: self, from: root, throughDepth: nil)
        // Reaching V vertices already requires V - 1 distinct edges.
        return !hasRunOut && tree.vertexCount == count ? tree : nil
    }
}

extension RootedTree where VertexDescriptor: Hashable {
    /// Indexes the tree, optionally stopping at a depth measured in edges from the root.
    ///
    /// The result records parent edges, depths and subtree boundaries. A limit of
    /// zero includes only the root. Children of vertices at the limit are never
    /// requested. Omit the limit only when the tree is finite.
    ///
    /// - Complexity: O(V) expected time and space for V included vertices,
    ///   assuming linear time to generate the child rows.
    public func indexed(throughDepth limit: UInt? = nil) -> IndexedRootedTree<Self> {
        IndexedRootedTree(indexing: self, from: root, throughDepth: limit)
    }
}

extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
    /// Checks the entire graph and indexes one rooted tree per component, including isolates.
    ///
    /// Undirected components use their first listed vertex as root. Directed edges
    /// must already point away from one root per component. Trees follow the
    /// vertex-list order of their roots. An empty graph produces an empty forest.
    ///
    /// - Returns: Nil for a cycle, multiple parents or cancellation.
    /// - Complexity: O(V + E) expected time and O(V) additional space.
    public func rootedForest() -> IndexedRootedForest<Self>? {
        var children = Set<VertexDescriptor>()
        if !isUndirected {
            for edge in edges() {
                guard !hasRunOut, let child = destination(of: edge), children.insert(child).inserted else { return nil }
            }
        }
        var forest = DepthFirstSearch<Self>.Forest(graph: self, observation: nil)
        var trees: [IndexedRootedTree<Self>] = []
        var reached = 0
        for vertex in vertices() {
            guard !hasRunOut else { return nil }
            guard !children.contains(vertex), forest.startTree(at: vertex) else { continue }
            let tree = IndexedRootedTree(base: self, root: vertex) {
                forest.advance(allowing: { _, _, _ in true })
            }
            reached += tree.vertexCount
            trees.append(tree)
        }
        guard reached == vertexCount, edgeCount == reached - trees.count, !hasRunOut else { return nil }
        return IndexedRootedForest(base: self, trees: trees)
    }
}
