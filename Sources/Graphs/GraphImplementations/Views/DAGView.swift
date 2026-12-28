/// A directed acyclic graph paired with a validated topological order.
///
/// Use `graph.acyclicView()`, `graph.acyclicView(using:)` or a saved order’s
/// `acyclicView(in:)`. The view retains the base graph and its descriptors.
/// Recreate it after changing shared topology or a filter predicate.
/// Vertex enumeration keeps the base order.
public struct DAGView<Base: IncidenceGraph & VertexListGraph>: TopologicallyOrderedGraph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    /// The graph that supplies the vertices and edges.
    public let base: Base
    /// The complete order supplied by the sort.
    public let topologicalOrder: [VertexDescriptor]

    @inlinable
    init(base: Base, topologicalOrder: [VertexDescriptor]) {
        self.base = base
        self.topologicalOrder = topologicalOrder
    }

    /// Enumerates the original vertices.
    @inlinable
    public func vertices() -> Base.Vertices { base.vertices() }
    /// The number of vertices, including isolates.
    @inlinable public var vertexCount: Int { topologicalOrder.count }
    /// Returns outgoing incidences in base order.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> Base.OutgoingEdges { base.outgoingEdges(of: vertex) }
    /// The number of outgoing incidences.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { base.outDegree(of: vertex) }
    /// Returns the original source.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }
    /// Returns the original destination.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }
}

extension TopologicalSortResult {
    /// Checks this order against the supplied graph and returns a view without sorting again.
    ///
    /// The graph can have different edges if the order still covers its vertices exactly
    /// once and every edge points forward. Validation and later queries need repeatable
    /// vertices and outgoing edges. For single-pass input, take a snapshot first.
    ///
    /// - Returns: A checked view, or nil for a cycle, an invalid order or cancellation.
    /// - Complexity: O(V + E) expected time and O(V) space with linear incidence traversal.
    @inlinable
    public func acyclicView<G: IncidenceGraph & VertexListGraph>(in graph: G) -> DAGView<G>? where G.VertexDescriptor == Vertex {
        acyclicView(in: graph, expectedIncidences: nil)
    }

    @inlinable
    func acyclicView<G: IncidenceGraph & VertexListGraph>(in graph: G, expectedIncidences: Int?) -> DAGView<G>? where G.VertexDescriptor == Vertex {
        guard isValid, graph.respectsTopologicalOrder(sortedVertices, expectedIncidences: expectedIncidences), !graph.hasRunOut else { return nil }
        return DAGView(base: graph, topologicalOrder: sortedVertices)
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Sorts once and checks that every edge points forward in the supplied order.
    /// The Connectivity trait provides `.kahn()` for the sort.
    ///
    /// Returns nil for a cycle, an incomplete or invalid order, or an interrupted sort.
    /// Sorting, validation and subsequent queries need repeatable vertices and outgoing edges.
    /// For single-pass input with hashable descriptors, call `snapshot()` before building the view.
    /// Validation takes O(V + E) time and O(V) space in addition to the chosen sort.
    @inlinable
    public func acyclicView(using algorithm: some TopologicalSortAlgorithm<Self>) -> DAGView<Self>? {
        guard !hasRunOut else { return nil }
        let result = topologicalSort(using: algorithm)
        let expected = algorithm is any ScansTopologicalInput ? result.scannedIncidences : nil
        return result.acyclicView(in: self, expectedIncidences: expected)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        /// Returns a directed acyclic view with Kahn's order, or nil for a cycle or interruption.
        /// Takes O(V + E) time and auxiliary space, including the sort.
        /// Validation reads the vertices and outgoing edges again after sorting.
        /// For single-pass input with hashable descriptors, use `snapshot().acyclicView()`.
        @inlinable
        public func acyclicView() -> DAGView<Self>? {
            acyclicView(using: .kahn())
        }
    #endif
}

extension DAGView: BidirectionalGraph where Base: BidirectionalGraph {
    /// Returns the original incoming incidences.
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> Base.IncomingEdges { base.incomingEdges(of: vertex) }
    /// The number of incoming incidences.
    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { base.inDegree(of: vertex) }
}
extension DAGView: EdgeListGraph where Base: EdgeListGraph {
    /// Enumerates original edges, including parallel edges.
    @inlinable
    public func edges() -> Base.Edges { base.edges() }
    /// The number of original edges.
    @inlinable public var edgeCount: Int { base.edgeCount }
}
extension DAGView: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}
extension DAGView: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}
extension DAGView: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension DAGView: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge value.
    @inlinable
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}
extension DAGView: EdgeLookupGraph where Base: EdgeLookupGraph {
    /// Looks up an edge in the original graph.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        base.edge(from: source, to: destination)
    }
}
extension DAGView: Sendable where Base: Sendable, VertexDescriptor: Sendable {}
extension DAGView: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

extension FilteredGraphView: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

extension FilteredGraphView: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// Restricts the existing order to surviving vertices without reading any edges.
    @inlinable public var topologicalOrder: LazyFilterSequence<Base.TopologicalOrder> { base.topologicalOrder.lazy.filter(includeVertex) }
}
extension ReversedGraphView: DirectedAcyclicGraph where Base: DirectedAcyclicGraph & BidirectionalGraph {}

extension ReversedGraphView: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph & BidirectionalGraph {
    /// Reverses the existing order without reading any edges.
    @inlinable public var topologicalOrder: ReversedCollection<Base.TopologicalOrder> { base.topologicalOrder.reversed() }
}
