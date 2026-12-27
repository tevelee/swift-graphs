/// A selection of complete links on the original vertex set, including isolates.
///
/// Use `retainingEdges(_:)` to select links. A symmetric undirected graph
/// keeps both incidences together. An arbitrary `filterEdges(where:)`
/// can split them, so only whole-link selection preserves every forest.
public struct SelectedEdges<Base: IncidenceGraph>: IncidenceGraph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor
    @usableFromInline let view: FilteredGraphView<Base>

    @inlinable
    init(_ view: FilteredGraphView<Base>) { self.view = view }

    /// The graph on which the selection was made.
    @inlinable
    public var base: Base { view.base }

    /// The retained incidences in base row order.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> FilteredGraphView<Base>.OutgoingEdges { view.outgoingEdges(of: vertex) }

    /// The number of retained outgoing incidences.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { view.outDegree(of: vertex) }

    /// The source of a retained incidence.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { view.source(of: edge) }

    /// The destination of a retained incidence.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { view.destination(of: edge) }

}

extension SelectedEdges: SelectedEndpoints {
    func visibleEndpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
        view.visibleEndpoints(of: edge)
    }
}

extension SelectedEdges: VertexListGraph where Base: VertexListGraph {
    /// All original vertices in base order.
    @inlinable
    public func vertices() -> Base.Vertices { base.vertices() }
    /// The number of vertices, including isolates.
    @inlinable
    public var vertexCount: Int { base.vertexCount }
}

extension SelectedEdges: EdgeListGraph where Base: EdgeListGraph {
    /// One representative per retained link.
    @inlinable
    public func edges() -> FilteredGraphView<Base>.Edges { view.edges() }
    /// The number of retained links.
    @inlinable
    public var edgeCount: Int { view.edgeCount }
}

// An induced subgraph lists edges through its outgoing rows. Share those
// rows through the selection's filter so replay never restores a removed link.
extension SelectedEdges: SelectedRowListing where Base: SelectedRowListing {
    static var hasSeparateListing: Bool { Base.hasSeparateListing }
    static var capturesBothDirections: Bool { Base.capturesBothDirections }
    var keepsPairs: Bool { view.keepsPairs }

    func edges(reading inputs: FilteredGraphInputs<VertexDescriptor, EdgeDescriptor>) -> Edges {
        view.edges(reading: inputs)
    }

    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>? {
        view.orderedSelection()
    }

    func selectedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        view.selectedReader(at: vertex)
    }
}

extension SelectedEdges: BidirectionalGraph where Base: BidirectionalGraph {
    /// Incoming incidences in base order.
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> some Sequence<EdgeDescriptor> { view.incomingEdges(of: vertex) }
    /// The number of retained incoming incidences.
    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { view.inDegree(of: vertex) }
}

extension SelectedEdges: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// The identity shared by both incidences.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }
    /// Removing all unpaired incidences can restore symmetry.
    public var exposesBothIncidences: Bool {
        if view.usesSelectedRows { return view.exposesBothIncidences }
        return base.exposesBothIncidences || view.exposesBothIncidences
    }
}

extension SelectedEdges: EdgeLookupGraph where VertexDescriptor: Equatable {
    /// Returns the first retained edge from the source to the destination.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        view.edge(from: source, to: destination)
    }
}
extension SelectedEdges: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
extension SelectedEdges: Forest where Base: Forest {}
extension SelectedEdges: RootedForest where Base: RootedForest {}
extension SelectedEdges: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}
extension SelectedEdges: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// Removing edges preserves the original order.
    @inlinable
    public var topologicalOrder: Base.TopologicalOrder { base.topologicalOrder }
}

extension SelectedEdges: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}
extension SelectedEdges: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}
extension SelectedEdges: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension SelectedEdges: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge value.
    @inlinable
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}

extension SelectedEdges: BipartiteGraph where Base: BipartiteGraph {
    /// The original left partition.
    @inlinable
    public func leftPartition() -> Base.PartitionVertices { base.leftPartition() }
    /// The original right partition.
    @inlinable
    public func rightPartition() -> Base.PartitionVertices { base.rightPartition() }
    /// The original side of the vertex.
    @inlinable
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? { base.partition(of: vertex) }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    extension SelectedEdges where Base == GridGraph {
        /// Returns a property map indexed by the original grid coordinates.
        @inlinable
        public func vertexMap<Value>(repeating value: Value) -> GridGraph.VertexMap<Value> { base.vertexMap(repeating: value) }
    }
#endif

extension SelectedEdges: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// Reads both positions together, leaving excluded positions empty.
    @inlinable
    public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        view.binaryEdges(of: vertex)
    }

    /// The retained left edge, if present.
    @inlinable
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { view.leftEdge(of: vertex) }

    /// The retained right edge, if present.
    @inlinable
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { view.rightEdge(of: vertex) }
}

extension SelectedEdges: PairedIncidenceSource where Base: PairedIncidenceSource {
    func reader(at vertex: VertexDescriptor, needsLookup: Bool) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        view.reader(at: vertex, needsLookup: needsLookup)
    }

    func sharedRows() -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        view.sharedRows()
    }
}

extension SelectedEdges: FilterInput, FilterLookup, RowLookup where VertexDescriptor: Hashable {}

extension SelectedEdges: FilteredRowLookup where VertexDescriptor: Equatable {
    var lookupView: FilteredGraphView<Base> { view }
}
