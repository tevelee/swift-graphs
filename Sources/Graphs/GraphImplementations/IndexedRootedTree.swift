/// A rooted tree with indexed traversal order, depth and subtree boundaries.
///
/// Use `graph.rooted(at:)` to check a whole graph, `tree.indexed(throughDepth:)`
/// to index a known tree, or `tree()` to reuse a saved source row. Descendants occupy consecutive positions in preorder.
/// A subtree shares these tables while hiding its root's former incoming edge.
///
/// The tree retains its base graph and the original descriptors. Keep the topology
/// stable while using the tree. On an undirected base, an edge is oriented from the
/// parent to the child, which can reverse the stored direction.
public struct IndexedRootedTree<Base: IncidenceGraph>: RootedTree, TopologicallyOrderedGraph, BidirectionalGraph, EdgeListGraph
where Base.VertexDescriptor: Hashable {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    /// The graph that supplies edge endpoints and properties.
    public let base: Base
    @usableFromInline let storage: TreeStorage<VertexDescriptor, EdgeDescriptor>
    @usableFromInline let bounds: Range<Int>

    @inlinable
    init(base: Base, storage: TreeStorage<VertexDescriptor, EdgeDescriptor>, bounds: Range<Int>) {
        self.base = base
        self.storage = storage
        self.bounds = bounds
    }

    /// The apex of this tree or subtree.
    @inlinable
    public var root: VertexDescriptor { storage.order[bounds.lowerBound] }

    /// Visits the single root of this tree or subtree.
    /// - Complexity: O(1) time and space.
    @inlinable
    public func roots() -> some Sequence<VertexDescriptor> {
        GraphCancellation(Self.self).elements(CollectionOfOne(root))
    }

    /// All vertices in depth-first preorder, with each parent before its children.
    @inlinable
    public var topologicalOrder: ArraySlice<VertexDescriptor> { hasRunOut ? [] : storage.order[bounds] }

    /// Returns the preorder slice. Its starting index can be nonzero.
    @inlinable
    public func vertices() -> ArraySlice<VertexDescriptor> { topologicalOrder }

    /// The number of vertices, including the root.
    @inlinable
    public var vertexCount: Int { hasRunOut ? 0 : bounds.count }

    /// All parent-to-child edges in child preorder.
    @inlinable
    public func edges() -> ArraySlice<EdgeDescriptor> { hasRunOut ? [] : storage.edges[bounds.lowerBound ..< (bounds.upperBound - 1)] }

    /// The number of edges in this tree.
    @inlinable
    public var edgeCount: Int { hasRunOut ? 0 : bounds.count - 1 }

    @inlinable
    func preorderIndex(of vertex: VertexDescriptor) -> Int? {
        guard let i = indexedValue(storage.positions[vertex], or: nil), bounds.contains(i) else { return nil }
        return i
    }

    /// Returns whether the vertex lies in this tree. Expected O(1).
    @inlinable
    public func contains(vertex: VertexDescriptor) -> Bool { preorderIndex(of: vertex) != nil }

    /// Returns the number of edges from the current root, or nil outside this tree. Expected O(1).
    @inlinable
    public func depth(of vertex: VertexDescriptor) -> Int? {
        preorderIndex(of: vertex).map { storage.nodes[$0].depth - storage.nodes[bounds.lowerBound].depth }
    }

    /// Returns whether `ancestor` lies strictly above `vertex` in this tree.
    /// A vertex is never its own strict ancestor. Expected O(1).
    @inlinable
    public func isAncestor(_ ancestor: VertexDescriptor, of vertex: VertexDescriptor) -> Bool {
        guard let a = preorderIndex(of: ancestor), let b = preorderIndex(of: vertex) else { return false }
        return a < b && b < storage.nodes[a].end
    }

    /// Returns the vertex and all its descendants as a tree, or nil for an unknown vertex.
    ///
    /// The new root has depth zero and no parent. The result shares storage with the
    /// entire tree and requires O(1) additional space and expected O(1) time.
    @inlinable
    public func subtree(rootedAt vertex: VertexDescriptor) -> Self? {
        guard let i = preorderIndex(of: vertex) else { return nil }
        return Self(base: base, storage: storage, bounds: i ..< storage.nodes[i].end)
    }

    /// Returns the child edges in their original traversal order.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
        guard let i = preorderIndex(of: vertex) else { return [] }
        return storage.nodes[i].children
    }

    /// Returns the number of immediate children.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { outgoingEdges(of: vertex).count }

    /// Returns the parent edge, or an empty slice at the root and outside this tree.
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> ArraySlice<EdgeDescriptor> {
        guard let i = preorderIndex(of: vertex), i != bounds.lowerBound else { return [] }
        return storage.edges[(i - 1) ..< i]
    }

    /// Returns one for each non-root vertex in this tree and zero otherwise.
    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { incomingEdges(of: vertex).count }

    @inlinable
    func endpoints(of edge: EdgeDescriptor) -> (parent: VertexDescriptor, child: VertexDescriptor)? {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut, let parent = base.source(of: edge),
            !cancellation.hasRunOut, let child = base.destination(of: edge),
            let i = preorderIndex(of: child), i != bounds.lowerBound,
            storage.order[storage.nodes[i].parent] == parent, !cancellation.hasRunOut,
            storage.matches?(storage.edges[i - 1], edge) != false, !cancellation.hasRunOut
        else { return nil }
        return (parent, child)
    }

    /// Returns the parent endpoint, or nil for an edge outside this tree.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { endpoints(of: edge)?.parent }

    /// Returns the child endpoint, or nil for an edge outside this tree.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { endpoints(of: edge)?.child }

}

extension IndexedRootedTree: EdgeLookupGraph {
    /// Returns the edge if `source` is the current parent of `destination`. Expected O(1).
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        guard let i = preorderIndex(of: destination), i != bounds.lowerBound,
            storage.order[storage.nodes[i].parent] == source, !hasRunOut
        else { return nil }
        return storage.edges[i - 1]
    }
}

extension IndexedRootedTree: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the vertex properties from the base graph.
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}
extension IndexedRootedTree: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the edge properties from the base graph.
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}
extension IndexedRootedTree: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension IndexedRootedTree: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the edge value from the base graph.
    @inlinable
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}
extension IndexedRootedTree: Sendable where Base: Sendable, VertexDescriptor: Sendable, EdgeDescriptor: Sendable {}
extension IndexedRootedTree: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

extension IndexedRootedTree: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    // Endpoint validation also checks descriptor identity on selected trees.
    @inlinable
    func retained(_ edge: EdgeDescriptor?) -> EdgeDescriptor? {
        guard let edge, destination(of: edge) != nil else { return nil }
        return edge
    }

    /// Reads both positions once, skipping the base at cutoffs and outside the subtree.
    @inlinable
    public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        guard outDegree(of: vertex) > 0 else { return (nil, nil) }
        let pair = base.binaryEdges(of: vertex)
        let left = retained(pair.left)
        let right = retained(pair.right)
        return hasRunOut ? (nil, nil) : (left, right)
    }

    /// The original left edge if it belongs to this tree.
    @inlinable
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? {
        outDegree(of: vertex) > 0 ? retained(base.leftEdge(of: vertex)) : nil
    }

    /// The original right edge if it belongs to this tree.
    @inlinable
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? {
        outDegree(of: vertex) > 0 ? retained(base.rightEdge(of: vertex)) : nil
    }
}
