/// One connected, nonempty undirected tree, with no designated root.
///
/// Use `tree()` to check a graph or `forest()` to keep every
/// component. Both directions use the original graph's incidence descriptors.
/// Choose an orientation with `rooted(at:)` when a parent or depth is needed.
/// Keep the underlying graph's topology and predicates stable.
public struct IndexedTree<Base: UndirectedIncidenceGraph>: Tree, UndirectedIncidenceGraph, BidirectionalGraph,
    VertexListGraph, EdgeListGraph, EdgeLookupGraph
where Base.VertexDescriptor: Hashable {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    // The DFS orientation is private. Store only the missing reverse incidences.
    @usableFromInline let index: IndexedRootedTree<Base>
    @usableFromInline let upward: [VertexDescriptor: EdgeDescriptor]

    @inlinable
    init?(_ index: IndexedRootedTree<Base>, upward: [VertexDescriptor: EdgeDescriptor]) {
        self.index = index
        let base = index.base
        for vertex in index.vertices().dropFirst() {
            guard !base.hasRunOut, let parent = index.parent(of: vertex),
                let edge = upward[vertex], base.destination(of: edge) == parent
            else { return nil }
        }
        guard !base.hasRunOut else { return nil }
        self.upward = upward
    }

    /// The graph supplying both incidences of every link.
    @inlinable
    public var base: Base { index.base }

    /// The vertices of this component in discovery order.
    @inlinable
    public func vertices() -> ArraySlice<VertexDescriptor> { index.vertices() }

    /// The number of vertices, including a possible singleton.
    @inlinable
    public var vertexCount: Int { index.vertexCount }

    /// One representative incidence of each undirected edge.
    @inlinable
    public func edges() -> ArraySlice<EdgeDescriptor> { index.edges() }

    /// The number of undirected edges.
    @inlinable
    public var edgeCount: Int { index.edgeCount }

    /// Tests membership in this component in expected O(1) time.
    @inlinable
    public func contains(vertex: VertexDescriptor) -> Bool { index.contains(vertex: vertex) }

    /// Returns the identity shared by both incidences.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    /// Returns the source in traversal direction, or nil outside this component.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? {
        guard let vertex = base.source(of: edge), contains(vertex: vertex) else { return nil }
        return vertex
    }

    /// Returns the destination in traversal direction, or nil outside this component.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? {
        guard let vertex = base.destination(of: edge), contains(vertex: vertex) else { return nil }
        return vertex
    }

    /// Returns the incidence from source to destination in expected O(1) time.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        if let edge = index.edge(from: source, to: destination) { return edge }
        guard index.edge(from: destination, to: source) != nil else { return nil }
        return indexedValue(upward[source], or: nil)
    }

    /// Lists the incidences pointing away from this vertex in O(degree) time.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
        var result: [EdgeDescriptor] = []
        if let edge = indexedValue(upward[vertex], or: nil) { result.append(edge) }
        result.append(contentsOf: index.outgoingEdges(of: vertex))
        return hasRunOut ? [] : result
    }

    /// Lists the incidences pointing toward this vertex in O(degree) time.
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
        var result = Array(index.incomingEdges(of: vertex))
        for child in index.children(of: vertex) {
            if let edge = upward[child] { result.append(edge) }
            if hasRunOut { return [] }
        }
        return hasRunOut ? [] : result
    }

    /// The number of neighbors of this vertex.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int {
        GraphCancellation(Self.self).combinedCount(index.outDegree(of: vertex), index.inDegree(of: vertex), +)
    }

    /// The number of neighbors of this vertex.
    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { outDegree(of: vertex) }

    /// Adapts a cost defined on the original graph.
    @inlinable
    public func costFromBase<Cost>(_ cost: CostDefinition<Base, Cost>) -> CostDefinition<Self, Cost> {
        cost.lifted { $0.base }
    }
}

extension IndexedTree: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}

extension IndexedTree: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}

extension IndexedTree: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension IndexedTree: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge value.
    @inlinable
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}
extension IndexedTree: Sendable where Base: Sendable, VertexDescriptor: Sendable, EdgeDescriptor: Sendable {}
extension IndexedTree: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
