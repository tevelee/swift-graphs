import OrderedCollections

// These strategies check the graph as they assign sides. Observing that
// same run does not require opening the vertex list or rows again.
@usableFromInline
protocol ValidatesBipartition {}
extension BreadthFirstBipartiteProperty: ValidatesBipartition {}
extension DepthFirstBipartiteProperty: ValidatesBipartition {}
extension ObservedAlgorithm: ValidatesBipartition where Base: ValidatesBipartition {}

/// A read-only view of a graph whose vertices admit a bipartition.
/// The partitions are computed once. Vertex and edge queries still read the base, so
/// supply repeatable sequences to traverse the view after validation.
/// If the base shares mutable topology, create a new view after it changes.
public struct BipartiteGraphView<Base: IncidenceGraph & VertexListGraph>: BipartiteGraph, IncidenceGraph, VertexListGraph
where Base.VertexDescriptor: Hashable {
    /// Vertex descriptors belong to the base graph.
    public typealias VertexDescriptor = Base.VertexDescriptor
    /// Edge descriptors retain the base graph's orientation and identity.
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    /// The graph supplying vertices, edges, and their properties.
    public let base: Base
    @usableFromInline let left: OrderedSet<VertexDescriptor>
    @usableFromInline let right: OrderedSet<VertexDescriptor>

    /// Validates all weak components in O(V + E) time. Returns nil for a loop or an odd cycle.
    @inlinable
    public init?(_ base: Base) {
        self.init(base, using: .bfs())
    }

    /// Preserves the strategy's side assignments and discovery order.
    /// Built-in BFS and DFS validate as they color. For a custom strategy,
    /// validation reads the vertices and outgoing rows after coloring.
    /// Returns nil for an incomplete, duplicate, conflicting or interrupted assignment.
    /// - Complexity: Custom strategies require an additional expected O(V + E) time and O(V) space.
    @inlinable
    public init?(_ base: Base, using algorithm: some BipartitionAlgorithm<Base>) {
        guard let partitions = base.bipartition(using: algorithm) else { return nil }
        if !(algorithm is any ValidatesBipartition) {
            do {
                try base.verifyBipartition(left: partitions.left, right: partitions.right)
            } catch {
                return nil
            }
        }
        let cancellation = GraphCancellation(Base.self)
        self.base = base
        left = cancellation.enabled ? OrderedSet(cancellation.elements(partitions.left)) : UniqueElements(partitions.left).orderedSet
        right = cancellation.enabled ? OrderedSet(cancellation.elements(partitions.right)) : UniqueElements(partitions.right).orderedSet
        guard !cancellation.hasRunOut else { return nil }
    }

    /// Assigns every vertex once, including isolates. Rejects any edge within a side.
    @inlinable
    public init?(_ base: Base, partition: (VertexDescriptor) -> BipartitePartition) {
        var left = OrderedSet<VertexDescriptor>()
        var right = OrderedSet<VertexDescriptor>()
        let cancellation = GraphCancellation(Base.self)
        for vertex in cancellation.elements(base.vertices()) {
            if left.contains(vertex) || right.contains(vertex) { continue }
            guard !cancellation.hasRunOut else { return nil }
            switch partition(vertex) {
                case .left: left.append(vertex)
                case .right: right.append(vertex)
            }
        }
        for vertex in JoinedSequences(left, right) {
            guard !cancellation.hasRunOut else { return nil }
            let other = left.contains(vertex) ? right : left
            for edge in base.outgoingEdges(of: vertex) {
                guard !cancellation.hasRunOut, let end = base.destination(of: edge), other.contains(end) else { return nil }
            }
        }
        guard !cancellation.hasRunOut else { return nil }
        self.base = base
        self.left = left
        self.right = right
    }

    /// Vertices in the left partition, including isolates for the default coloring.
    @inlinable
    public func leftPartition() -> UniqueElements<VertexDescriptor> { hasRunOut ? [] : UniqueElements(left) }

    /// Vertices in the right partition.
    @inlinable
    public func rightPartition() -> UniqueElements<VertexDescriptor> { hasRunOut ? [] : UniqueElements(right) }

    /// Returns the validated partition, or nil for a vertex outside the base graph.
    @inlinable
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? {
        if indexedValue(left.contains(vertex), or: false) { return .left }
        if indexedValue(right.contains(vertex), or: false) { return .right }
        return nil
    }

    /// Enumerates the original vertices.
    @inlinable public func vertices() -> Base.Vertices { base.vertices() }
    /// The number of vertices in the base graph.
    @inlinable public var vertexCount: Int { base.vertexCount }
    /// Returns the original outgoing edges of a vertex.
    @inlinable public func outgoingEdges(of vertex: VertexDescriptor) -> Base.OutgoingEdges { base.outgoingEdges(of: vertex) }
    /// The original source of an edge.
    @inlinable public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }
    /// The original destination of an edge.
    @inlinable public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }
    /// The number of outgoing edges of a vertex.
    @inlinable public func outDegree(of vertex: VertexDescriptor) -> Int { base.outDegree(of: vertex) }
}

extension BipartiteGraphView: Sendable where Base: Sendable, VertexDescriptor: Sendable {}

extension BipartiteGraphView: EdgeListGraph where Base: EdgeListGraph {
    /// Enumerates the original edges.
    @inlinable public func edges() -> Base.Edges { base.edges() }
    /// The number of original edges.
    @inlinable public var edgeCount: Int { base.edgeCount }
}

extension BipartiteGraphView: BidirectionalGraph where Base: BidirectionalGraph {
    /// Returns the original incoming edges of a vertex.
    @inlinable public func incomingEdges(of vertex: VertexDescriptor) -> Base.IncomingEdges { base.incomingEdges(of: vertex) }
    /// The number of incoming edges of a vertex.
    @inlinable public func inDegree(of vertex: VertexDescriptor) -> Int { base.inDegree(of: vertex) }
}

extension BipartiteGraphView: AdjacencyGraph where Base: AdjacencyGraph {
    /// Returns adjacent vertices in base order.
    @inlinable public func adjacentVertices(of vertex: VertexDescriptor) -> Base.AdjacentVertices { base.adjacentVertices(of: vertex) }
}

extension BipartiteGraphView: EdgeLookupGraph where Base: EdgeLookupGraph {
    /// Looks up an edge using the base graph.
    @inlinable public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? { base.edge(from: source, to: destination) }
}

extension BipartiteGraphView: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// The underlying undirected edge identity.
    @inlinable public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    /// Whether the base graph exposes both incidences of every edge.
    @inlinable public var exposesBothIncidences: Bool { base.exposesBothIncidences }
}

extension BipartiteGraphView: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    @inlinable public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}

extension BipartiteGraphView: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    @inlinable public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}

extension BipartiteGraphView: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Returns a bipartite view suitable for matching, or nil when the graph cannot be partitioned.
    ///
    /// Use this when the partitions are unknown. The first vertex of each weak component
    /// starts on the left, including isolated vertices. On a ``BipartiteGraph``, use its
    /// declared partitions directly to retain the chosen sides.
    /// Infers both sides with a chosen coloring strategy.
    @inlinable
    public func bipartiteView(using algorithm: some BipartitionAlgorithm<Self>) -> BipartiteGraphView<Self>? {
        BipartiteGraphView(self, using: algorithm)
    }

    /// Calls `partition` once per distinct vertex in first encounter order.
    /// Validates the assigned sides without changing edge identity or direction.
    @inlinable
    public func bipartiteView(partition: (VertexDescriptor) -> BipartitePartition) -> BipartiteGraphView<Self>? {
        BipartiteGraphView(self, partition: partition)
    }

    /// Infers both sides by breadth-first search.
    @inlinable
    public func bipartiteView() -> BipartiteGraphView<Self>? { BipartiteGraphView(self) }
}
