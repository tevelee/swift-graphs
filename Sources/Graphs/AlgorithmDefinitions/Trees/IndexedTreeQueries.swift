extension UndirectedIncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Checks that the whole graph is a nonempty undirected tree.
    /// Returns nil for missing reverse incidences, disconnection, cycles or cancellation.
    /// - Complexity: O(V + E) expected time and O(V) additional space.
    @inlinable
    public func tree() -> IndexedTree<Self>? {
        guard !hasRunOut, exposesBothIncidences else { return nil }
        return undirectedComponents(single: true, savingReverse: true, build: { IndexedTree($0, upward: $1) })?.first
    }

    /// Returns one undirected tree per component, ordered by first listed vertex.
    /// Isolates become singletons. An empty graph gives an empty forest.
    /// Returns nil for missing reverse incidences, cycles or cancellation.
    /// - Complexity: O(V + E) expected time and O(V) additional space.
    @inlinable
    public func forest() -> IndexedForest<Self>? {
        guard !hasRunOut, exposesBothIncidences,
            let result = undirectedComponents(single: false, savingReverse: true, build: { IndexedTree($0, upward: $1) })
        else { return nil }
        return IndexedForest(base: self, trees: result)
    }
}

extension IndexedRootedTree {
    /// Returns the path from this tree's root to a vertex in the tree.
    /// - Complexity: Expected O(k + 1) time and space for a path of k edges.
    @inlinable
    public func path(to destination: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        path(from: root, to: destination)
    }

    /// Returns the downward path from a vertex to itself or a descendant.
    /// Returns nil for a vertex outside this tree or a route that would need a parent edge in reverse.
    /// - Complexity: Expected O(k + 1) time and space for a path of k edges, O(1) if unreachable.
    @inlinable
    public func path(from source: VertexDescriptor, to destination: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        indexedPath(from: source, to: destination, upward: nil)
    }

    @inlinable
    func indexedPath(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        upward: [VertexDescriptor: EdgeDescriptor]?
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        guard var start = preorderIndex(of: source), var end = preorderIndex(of: destination) else { return nil }
        let cancellation = GraphCancellation(Self.self)
        var vertices = [source]
        var edges: [EdgeDescriptor] = []

        // Only an undirected tree can climb to the first ancestor whose subtree contains the destination.
        while end < start || end >= storage.nodes[start].end {
            guard let upward, !cancellation.hasRunOut, let edge = upward[storage.order[start]], !cancellation.hasRunOut else { return nil }
            edges.append(edge)
            start = storage.nodes[start].parent
            vertices.append(storage.order[start])
        }

        // Each non-root preorder position i has its incoming edge at i - 1.
        // Walking back from the destination produces only the downward leg in reverse.
        let split = edges.count
        while end != start {
            guard !cancellation.hasRunOut else { return nil }
            vertices.append(storage.order[end])
            edges.append(storage.edges[end - 1])
            end = storage.nodes[end].parent
        }
        vertices[(split + 1)...].reverse()
        edges[split...].reverse()
        guard !cancellation.hasRunOut else { return nil }
        return GraphPath(source: source, destination: destination, vertices: vertices, edges: edges)
    }
}

extension IndexedTree {
    /// Returns the unique path between two vertices, or nil if either is absent.
    /// Each edge points along the path, including when traversing a stored link in reverse.
    /// - Complexity: Expected O(k + 1) time and space for a path of k edges.
    @inlinable
    public func path(from source: VertexDescriptor, to destination: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        index.indexedPath(from: source, to: destination, upward: upward)
    }

    /// Sums the hop distances from each vertex to all the others.
    /// Returns an empty dictionary if any sum exceeds the fixed-width count type.
    /// - Complexity: O(V) expected time and space for fixed-width counts.
    @inlinable
    public func distanceSums<Count: BinaryInteger>(as type: Count.Type = Int.self) -> [VertexDescriptor: Count] {
        index.distanceSums(as: type)
    }
}

extension ForestIndex where Component == IndexedRootedTree<Base> {
    /// Returns the downward path within one component, or nil if no such path exists.
    /// - Complexity: Expected O(k + 1) time and space for a path of k edges, O(1) if unreachable.
    @inlinable
    public func path(from source: VertexDescriptor, to destination: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        tree(containing: source)?.path(from: source, to: destination)
    }
}

extension ForestIndex where Base: UndirectedIncidenceGraph, Component == IndexedTree<Base> {
    /// Returns the path in either direction within one component, or nil if no such path exists.
    /// - Complexity: Expected O(k + 1) time and space for a path of k edges, O(1) if unreachable.
    @inlinable
    public func path(from source: VertexDescriptor, to destination: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        tree(containing: source)?.path(from: source, to: destination)
    }
}

extension Forest where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Returns the unique path following the visible incidences, or nil for
    /// missing vertices, different components or an unreachable destination.
    /// - Complexity: O(V) expected work and space on a finite forest.
    @inlinable
    public func path(from source: VertexDescriptor, to destination: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        guard vertices().contains(source) else { return nil }
        return shortestPath(from: source, to: destination)
    }
}
