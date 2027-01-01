extension VertexListGraph where Self: IncidenceGraph, VertexDescriptor: Hashable {
    /// Orients a whole tree away from `root` and indexes its descendants.
    ///
    /// An undirected tree admits any vertex as root. In a directed graph the
    /// edges must already lead away from the requested root. To select a
    /// spanning tree first, restrict the graph to the chosen edges.
    /// A repeated vertex in the listing represents the same vertex.
    ///
    /// - Returns: A tree covering every vertex, or nil if the graph is empty,
    ///   the root is absent, any vertex is unreachable, the graph has an extra
    ///   edge, or the traversal was interrupted.
    /// - Complexity: O(V + E) expected time and O(V) additional space.
    @inlinable
    public func rooted(at root: VertexDescriptor) -> IndexedRootedTree<Self>? {
        guard !hasRunOut else { return nil }
        // An edge filter can inspect and retain a single-pass listing while
        // checking symmetry. Let that check run before we consume the list.
        let undirected = isUndirected
        guard !hasRunOut else { return nil }
        if let stored = independentTreeListing {
            // Stored counts can rule out a tree before opening any rows.
            let count = vertexCount
            guard count > 0, !hasRunOut, stored.edgeCount == count - 1, !hasRunOut, contains(vertex: root), !hasRunOut else { return nil }
            let tree = IndexedRootedTree(indexing: self, from: root, throughDepth: nil)
            return !hasRunOut && tree.vertexCount == count ? tree : nil
        }

        // A count can consume the only listing. Keep its membership index so
        // a repeated vertex or an unlisted child cannot stand in for an isolate.
        let listing = vertexIndex().descriptors
        guard !hasRunOut, listing.contains(root), !hasRunOut else { return nil }
        var forest = DepthFirstSearchVisits<Self>.Forest(graph: self, observation: nil)
        guard forest.startTree(at: root),
            let tree = checkedComponent(at: root, in: &forest, undirected: undirected, within: listing),
            tree.vertexCount == listing.count
        else { return nil }
        return tree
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
    @inlinable
    public func indexed(throughDepth limit: Int? = nil) -> IndexedRootedTree<Self> {
        precondition(limit ?? 0 >= 0, "A depth cannot be negative")
        return IndexedRootedTree(indexing: self, from: root, throughDepth: limit)
    }
}

extension VertexListGraph where Self: IncidenceGraph, VertexDescriptor: Hashable {
    /// Checks the entire graph and indexes one rooted tree per component, including isolates.
    ///
    /// Undirected components use their first listed vertex as root. Directed edges
    /// must already point away from one root per component. Roots follow
    /// their order of first appearance. An empty graph produces an empty forest.
    ///
    /// - Returns: Nil for a cycle, multiple parents or cancellation.
    /// - Complexity: O(V + E) expected time and O(V) additional space.
    @inlinable
    public func rootedForest() -> IndexedRootedForest<Self>? {
        guard !hasRunOut else { return nil }
        if isUndirected {
            guard let trees = undirectedComponents(single: false, savingReverse: false, build: { tree, _ in tree }) else { return nil }
            return IndexedRootedForest(base: self, trees: trees)
        }

        // A root may be listed after its descendants. Record children while
        // finding roots, since listing edges can consume the same rows.
        let cancellation = GraphCancellation(Self.self)
        let listing = vertexIndex().descriptors
        var children: Set<VertexDescriptor> = []
        var rows = TreeRows<VertexDescriptor, EdgeDescriptor>()
        for parent in listing {
            guard !hasRunOut else { return nil }
            for edge in cancellation.elements(outgoingEdges(of: parent)) {
                guard let child = destination(of: edge), !hasRunOut, listing.contains(child), !hasRunOut,
                    children.insert(child).inserted
                else { return nil }
                rows.append(from: parent, to: child, via: edge)
            }
        }
        var trees: [IndexedRootedTree<Self>] = []
        var reached = 0
        for vertex in listing {
            guard !hasRunOut else { return nil }
            guard !children.contains(vertex) else { continue }
            guard let tree = IndexedRootedTree(base: self, root: vertex, component: rows) else { return nil }
            reached += tree.vertexCount
            trees.append(tree)
        }
        // A cycle has no root and leaves vertices outside all components.
        guard reached == listing.count, rows.count == reached - trees.count, !hasRunOut else { return nil }
        return IndexedRootedForest(base: self, trees: trees)
    }

    // Only stored counts can be read independently of a single-pass traversal.
    @inlinable
    var independentTreeListing: (any EdgeListGraph)? {
        guard Self.self is any IndependentListCounts.Type else { return nil }
        return self as? any EdgeListGraph
    }

    // In a tree each discovery accounts for one directed edge, or exactly
    // two incidences when undirected. Count every occurrence, even a loop or
    // parallel edge that the DFS skips because its destination was visited.
    @inlinable
    func checkedComponent(
        at root: VertexDescriptor,
        in forest: inout DepthFirstSearchVisits<Self>.Forest,
        undirected: Bool,
        within listing: UniqueElements<VertexDescriptor>? = nil,
        onReturn: (EdgeDescriptor) -> Void = { _ in }
    ) -> IndexedRootedTree<Self>? {
        var incidences = 0
        let tree = IndexedRootedTree(base: self, root: root) {
            forest.advance(
                until: { _ in
                    incidences += 1
                    return false
                },
                untilBackEdge: { _, edge in
                    onReturn(edge)
                    return false
                },
                allowing: { _, child, _ in listing?.contains(child) != false }
            )
        }
        guard !hasRunOut, incidences == tree.edgeCount * (undirected ? 2 : 1) else { return nil }
        return tree
    }

    @inlinable
    func undirectedComponents<Component>(
        single: Bool,
        savingReverse: Bool,
        build: (IndexedRootedTree<Self>, [VertexDescriptor: EdgeDescriptor]) -> Component?
    ) -> [Component]? {
        guard !hasRunOut else { return nil }
        if single, let stored = independentTreeListing {
            let count = vertexCount
            guard count > 0, !hasRunOut, stored.edgeCount == count - 1, !hasRunOut else { return nil }
        }
        var forest = DepthFirstSearchVisits<Self>.Forest(graph: self, observation: nil)
        var trees: [Component] = []
        // Preserve early exits on single-pass inputs. A discovery can precede
        // its listing, so count distinct listed vertices independently of DFS.
        let unique = Self.self is any IndependentListCounts.Type
        var seen: Set<VertexDescriptor> = []
        var listed = 0
        var reached = 0
        for vertex in GraphCancellation(Self.self).elements(vertices()) {
            if !unique && !seen.insert(vertex).inserted { continue }
            guard !hasRunOut else { return nil }
            listed += 1
            guard forest.startTree(at: vertex) else { continue }
            guard !single || trees.isEmpty else { return nil }
            var upward: [VertexDescriptor: EdgeDescriptor] = [:]
            guard
                let tree = checkedComponent(
                    at: vertex,
                    in: &forest,
                    undirected: true,
                    onReturn: { edge in
                        if savingReverse, let child = source(of: edge) { upward[child] = edge }
                    }
                ), let component = build(tree, upward)
            else { return nil }
            reached += tree.vertexCount
            trees.append(component)
        }
        return !hasRunOut && reached == listed ? trees : nil
    }
}
