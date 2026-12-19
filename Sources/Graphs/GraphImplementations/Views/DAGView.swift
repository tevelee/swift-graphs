/// A directed acyclic graph paired with a validated topological order.
///
/// Construct this view with `acyclicView()` or `acyclicView(using:)`. It retains the
/// base graph and its descriptors. Recreate it after changing shared topology or
/// a filter predicate. Vertex enumeration keeps the base order.
public struct DAGView<Base: IncidenceGraph & VertexListGraph>: TopologicallyOrderedGraph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    /// The graph that supplies the vertices and edges.
    public let base: Base
    /// The complete order supplied by the sort.
    public let topologicalOrder: [VertexDescriptor]

    /// Enumerates the original vertices.
    public func vertices() -> Base.Vertices { base.vertices() }
    /// The number of vertices, including isolates.
    public var vertexCount: Int { topologicalOrder.count }
    /// Returns outgoing incidences in base order.
    public func outgoingEdges(of vertex: VertexDescriptor) -> Base.OutgoingEdges { base.outgoingEdges(of: vertex) }
    /// The number of outgoing incidences.
    public func outDegree(of vertex: VertexDescriptor) -> Int { base.outDegree(of: vertex) }
    /// Returns the original source.
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }
    /// Returns the original destination.
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }
    /// Adapts a cost defined on the base graph.
    public func costFromBase<Cost>(_ cost: CostDefinition<Base, Cost>) -> CostDefinition<Self, Cost> {
        cost.lifted { $0.base }
    }
}

// A custom strategy can supply an order saved from another graph. Only
// compare scans when the strategy actually traverses this view's base.
private protocol ScansTopologicalInput {}
#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension Kahn: ScansTopologicalInput {}
    extension DFSTopologicalSort: ScansTopologicalInput {}
#endif
extension ObservedAlgorithm: ScansTopologicalInput where Base: ScansTopologicalInput {}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Sorts once and checks that every edge points forward in the supplied order.
    /// Returns nil for a cycle, an incomplete or invalid order, or an interrupted sort.
    /// Sorting, validation and subsequent queries need repeatable vertices and outgoing edges.
    /// For single-pass input with hashable descriptors, call `snapshot()` before building the view.
    /// Validation takes O(V + E) time and O(V) space in addition to the chosen sort.
    public func acyclicView(using algorithm: some TopologicalSortAlgorithm<Self>) -> DAGView<Self>? {
        guard !hasRunOut else { return nil }
        let result = topologicalSort(using: algorithm)
        let order = result.sortedVertices
        let expected = algorithm is any ScansTopologicalInput ? result.scannedIncidences : nil
        guard result.isValid, respectsTopologicalOrder(order, expectedIncidences: expected) else { return nil }
        return hasRunOut ? nil : DAGView(base: self, topologicalOrder: order)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        /// Returns a directed acyclic view with Kahn's order, or nil for a cycle or interruption.
        /// Takes O(V + E) time and auxiliary space, including the sort.
        /// Validation reads the vertices and outgoing edges again after sorting.
        /// For single-pass input with hashable descriptors, use `snapshot().acyclicView()`.
        public func acyclicView() -> DAGView<Self>? {
            acyclicView(using: .kahn())
        }
    #endif
}

extension DAGView: BidirectionalGraph where Base: BidirectionalGraph {
    /// Returns the original incoming incidences.
    public func incomingEdges(of vertex: VertexDescriptor) -> Base.IncomingEdges { base.incomingEdges(of: vertex) }
    /// The number of incoming incidences.
    public func inDegree(of vertex: VertexDescriptor) -> Int { base.inDegree(of: vertex) }
}
extension DAGView: EdgeListGraph where Base: EdgeListGraph {
    /// Enumerates original edges, including parallel edges.
    public func edges() -> Base.Edges { base.edges() }
    /// The number of original edges.
    public var edgeCount: Int { base.edgeCount }
}
extension DAGView: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}
extension DAGView: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}
extension DAGView: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension DAGView: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge value.
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}
extension DAGView: EdgeLookupGraph where Base: EdgeLookupGraph {
    /// Looks up an edge in the original graph.
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        base.edge(from: source, to: destination)
    }
}
extension DAGView: Sendable where Base: Sendable, VertexDescriptor: Sendable {}
extension DAGView: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

extension FilteredGraphView: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

extension FilteredGraphView: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// Restricts the existing order to surviving vertices without reading any edges.
    public var topologicalOrder: LazyFilterSequence<Base.TopologicalOrder> { base.topologicalOrder.lazy.filter(includeVertex) }
}
extension ReversedGraphView: DirectedAcyclicGraph where Base: DirectedAcyclicGraph & BidirectionalGraph {}

extension ReversedGraphView: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph & BidirectionalGraph {
    /// Reverses the existing order without reading any edges.
    public var topologicalOrder: ReversedCollection<Base.TopologicalOrder> { base.topologicalOrder.reversed() }
}
