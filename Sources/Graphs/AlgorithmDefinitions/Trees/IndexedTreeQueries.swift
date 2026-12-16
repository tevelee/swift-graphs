extension UndirectedIncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
    /// Checks that the whole graph is a nonempty undirected tree.
    /// Returns nil for missing reverse incidences, disconnection, cycles or cancellation.
    /// - Complexity: O(V + E) expected time and O(V) additional space.
    public func tree() -> IndexedTree<Self>? {
        guard !hasRunOut else { return nil }
        var listed = vertices().makeIterator()
        guard exposesBothIncidences, let start = listed.next(),
            let index = rooted(at: start)
        else { return nil }
        return IndexedTree(index)
    }

    /// Returns one undirected tree per component, ordered by first listed vertex.
    /// Isolates become singletons. An empty graph gives an empty forest.
    /// Returns nil for missing reverse incidences, cycles or cancellation.
    /// - Complexity: O(V + E) expected time and O(V) additional space.
    public func forest() -> IndexedForest<Self>? {
        guard exposesBothIncidences, let components = rootedForest() else { return nil }
        var result: [IndexedTree<Self>] = []
        for component in components.trees {
            guard !hasRunOut, let tree = IndexedTree(component) else { return nil }
            result.append(tree)
        }
        return IndexedForest(base: self, trees: result)
    }
}

extension IndexedTree {
    /// Returns the unique path between two vertices, or nil if either is absent.
    /// Each edge points along the path, including when traversing a stored link in reverse.
    /// - Complexity: Expected O(k + 1) time and space for a path of k edges.
    public func path(from source: VertexDescriptor, to destination: VertexDescriptor) -> Path<VertexDescriptor, EdgeDescriptor>? {
        guard let common = index.lowestCommonAncestor(of: source, and: destination) else { return nil }
        var vertices = [source]
        var edges: [EdgeDescriptor] = []
        var current = source
        while current != common {
            guard !hasRunOut, let parent = index.parent(of: current), let edge = edge(from: current, to: parent) else { return nil }
            edges.append(edge)
            vertices.append(parent)
            current = parent
        }
        guard
            let tail = Path(
                from: common,
                to: destination,
                in: index,
                limit: edgeCount,
                predecessor: { vertex in
                    hasRunOut ? nil : index.incomingEdges(of: vertex).first
                }
            )
        else { return nil }
        vertices.append(contentsOf: tail.vertices.dropFirst())
        edges.append(contentsOf: tail.edges)
        return Path(source: source, destination: destination, vertices: vertices, edges: edges)
    }

    /// Sums the hop distances from each vertex to all the others.
    /// - Complexity: O(V) expected time and space for fixed-width counts.
    public func distanceSums<Count: BinaryInteger>(as type: Count.Type = Int.self) -> [VertexDescriptor: Count] {
        index.distanceSums(as: type)
    }
}

extension Forest where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Returns the unique path following the visible incidences, or nil for
    /// missing vertices, different components or an unreachable destination.
    /// - Complexity: O(V) expected work and space on a finite forest.
    public func path(from source: VertexDescriptor, to destination: VertexDescriptor) -> Path<VertexDescriptor, EdgeDescriptor>? {
        guard vertices().contains(source) else { return nil }
        return shortestPath(from: source, to: destination)
    }
}
