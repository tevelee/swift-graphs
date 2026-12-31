import OrderedCollections

/// An undirected forest with one indexed tree per component, including isolates.
public typealias IndexedForest<Base: UndirectedIncidenceGraph> = ForestIndex<Base, IndexedTree<Base>>
where Base.VertexDescriptor: Hashable

/// A forest oriented away from its roots, with one indexed tree per component.
public typealias IndexedRootedForest<Base: IncidenceGraph> = ForestIndex<Base, IndexedRootedTree<Base>>
where Base.VertexDescriptor: Hashable

/// A forest indexed by vertex, sharing the descriptors and properties of its base.
///
/// Use the forest directly for graph queries, or choose a component with
/// `tree(containing:)`. Each tree's vertices are consecutive in forest order.
/// Keep the underlying topology stable while using this index.
public struct ForestIndex<Base: IncidenceGraph, Component: Tree & VertexListGraph & EdgeListGraph & BidirectionalGraph & EdgeLookupGraph>:
    Forest, VertexListGraph, EdgeListGraph, BidirectionalGraph, EdgeLookupGraph
where Base.VertexDescriptor: Hashable, Component.VertexDescriptor == Base.VertexDescriptor, Component.EdgeDescriptor == Base.EdgeDescriptor {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    /// The graph supplying the original descriptors.
    public let base: Base
    /// The disjoint components in discovery order.
    public let trees: [Component]
    @usableFromInline let owners: OrderedDictionary<VertexDescriptor, Int>

    @inlinable
    init?(base: Base, trees: [Component]) {
        var owners: OrderedDictionary<VertexDescriptor, Int> = [:]
        for (index, tree) in trees.enumerated() {
            for vertex in tree.vertices() {
                guard !base.hasRunOut, owners.updateValue(index, forKey: vertex) == nil else { return nil }
            }
        }
        guard !base.hasRunOut else { return nil }
        self.base = base
        self.trees = trees
        self.owners = owners
    }

    /// The component containing this vertex, or nil outside the forest. Expected O(1).
    @inlinable
    public func tree(containing vertex: VertexDescriptor) -> Component? { indexedValue(owners[vertex], or: nil).map { trees[$0] } }

    /// Vertices in component order.
    @inlinable
    public func vertices() -> UniqueElements<VertexDescriptor> { hasRunOut ? [] : UniqueElements(owners.keys) }

    /// The number of vertices across all components.
    @inlinable
    public var vertexCount: Int { hasRunOut ? 0 : owners.count }

    /// Each logical edge once, in component order.
    @inlinable
    public func edges() -> some Sequence<EdgeDescriptor> {
        let cancellation = GraphCancellation(Self.self)
        let components = trees.lazy.prefix { _ in !cancellation.hasRunOut }
        return cancellation.elements(components.flatMap { $0.edges() })
    }

    /// The number of links across all components.
    @inlinable
    public var edgeCount: Int { hasRunOut ? 0 : owners.count - trees.count }

    /// The origin of a selected incidence.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? {
        guard !hasRunOut, let source = base.source(of: edge) else { return nil }
        return tree(containing: source)?.source(of: edge)
    }

    /// The destination of a selected incidence.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? {
        guard !hasRunOut, let destination = base.destination(of: edge) else { return nil }
        return tree(containing: destination)?.destination(of: edge)
    }

    /// The selected incidence between two vertices, if present.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        tree(containing: source)?.edge(from: source, to: destination)
    }

    /// The component's outgoing row, empty outside the forest.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
        guard let tree = tree(containing: vertex) else { return [] }
        return Array(tree.outgoingEdges(of: vertex))
    }

    /// The component's incoming row, empty outside the forest.
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
        guard let tree = tree(containing: vertex) else { return [] }
        return Array(tree.incomingEdges(of: vertex))
    }

    /// The number of outgoing incidences.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { tree(containing: vertex)?.outDegree(of: vertex) ?? 0 }

    /// The number of incoming incidences.
    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { tree(containing: vertex)?.inDegree(of: vertex) ?? 0 }

}

extension ForestIndex: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph, Component == IndexedTree<Base> {
    /// The original identity shared by both incidences.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }
}

extension ForestIndex: DirectedAcyclicGraph, RootedForest, TopologicallyOrderedGraph where Component == IndexedRootedTree<Base> {
    /// Visits the saved roots in component order, including isolates.
    /// - Complexity: O(1) time per root and O(1) additional space.
    @inlinable
    public func roots() -> some Sequence<VertexDescriptor> {
        GraphCancellation(Self.self).elements(trees.lazy.map(\.root))
    }

    /// Concatenates the component preorders, placing every parent before its children.
    @inlinable
    public var topologicalOrder: UniqueElements<VertexDescriptor> { vertices() }
}

extension ForestIndex: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}
extension ForestIndex: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}
extension ForestIndex: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension ForestIndex: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge value.
    @inlinable
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}
extension ForestIndex: Sendable where Base: Sendable, Component: Sendable, VertexDescriptor: Sendable {}
extension ForestIndex: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

extension ForestIndex: BinaryIncidenceGraph where Component: BinaryIncidenceGraph {
    /// Reads both positions from the vertex's component in one query.
    @inlinable
    public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        tree(containing: vertex)?.binaryEdges(of: vertex) ?? (nil, nil)
    }

    /// The left edge within the vertex's component.
    @inlinable
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { tree(containing: vertex)?.leftEdge(of: vertex) }

    /// The right edge within the vertex's component.
    @inlinable
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { tree(containing: vertex)?.rightEdge(of: vertex) }
}
