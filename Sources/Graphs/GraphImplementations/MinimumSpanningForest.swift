import OrderedCollections

/// Minimum-weight links spanning every covered component, including isolates.
///
/// The forest retains the base graph and its descriptors. Use `edges()` for
/// selected links in acceptance order. On a symmetric undirected graph each
/// link appears once there and in both directions in the incidence rows.
/// Keep the underlying topology and predicates stable.
public struct MinimumSpanningForest<Base: IncidenceGraph, Weight: AdditiveArithmetic & Comparable>:
    Forest, VertexListGraph, EdgeListGraph, BidirectionalGraph, EdgeLookupGraph
where Base.VertexDescriptor: Hashable {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor
    private typealias Row = (outgoing: [EdgeDescriptor], incoming: [EdgeDescriptor])

    /// The graph supplying vertex and edge properties.
    public let base: Base
    /// Sum of the selected edge weights across all covered components.
    public let totalWeight: Weight
    private let selected: [EdgeDescriptor]
    private let rows: OrderedDictionary<VertexDescriptor, Row>

    /// Creates a forest from a strategy's selected links and covered vertices.
    ///
    /// Returns nil for missing endpoints, self-loops, repeated links or cycles.
    /// Supply valid base descriptors and the sum of the selected weights.
    /// - Complexity: Near-linear expected time, plus any scans of destination
    ///   rows needed to recover reverse incidences on custom undirected graphs.
    public init?(in graph: Base, vertices: some Sequence<VertexDescriptor>, edges: [EdgeDescriptor], totalWeight: Weight) {
        let covered = OrderedSet(vertices)
        var components = DisjointSetForest(count: covered.count)
        for edge in edges {
            guard !graph.hasRunOut,
                let source = graph.source(of: edge), let a = covered.firstIndex(of: source),
                let destination = graph.destination(of: edge), let b = covered.firstIndex(of: destination)
            else { return nil }
            let first = components.root(of: a)
            let second = components.root(of: b)
            guard first != second else { return nil }
            components.joinRoots(first, second)
        }
        self.init(unchecked: graph, vertices: covered, edges: edges, totalWeight: totalWeight)
        guard !graph.hasRunOut else { return nil }
    }

    // Built-in strategies have already established acyclicity during selection.
    @usableFromInline
    init(unchecked graph: Base, vertices: some Sequence<VertexDescriptor>, edges: [EdgeDescriptor], totalWeight: Weight) {
        base = graph
        self.totalWeight = totalWeight
        selected = edges
        var rows: OrderedDictionary<VertexDescriptor, Row> = [:]
        rows.reserveCapacity(vertices.underestimatedCount)
        for vertex in vertices { rows[vertex] = ([], []) }
        for edge in graph.membershipDescriptors(for: edges) {
            guard let source = graph.source(of: edge), let destination = graph.destination(of: edge) else { continue }
            rows[source]?.outgoing.append(edge)
            rows[destination]?.incoming.append(edge)
        }
        self.rows = rows
    }

    /// Covered vertices in strategy order.
    public func vertices() -> OrderedSet<VertexDescriptor> { rows.keys }

    /// One representative per selected link in acceptance order.
    public func edges() -> [EdgeDescriptor] { selected }

    /// Number of covered vertices.
    public var vertexCount: Int { rows.count }

    /// Number of selected links.
    public var edgeCount: Int { selected.count }

    /// Whether this vertex is covered, including a possible singleton.
    public func contains(vertex: VertexDescriptor) -> Bool { rows[vertex] != nil }

    /// Original source of a selected incidence.
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }

    /// Original destination of a selected incidence.
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }

    /// Selected incidences leaving this vertex.
    public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { rows[vertex]?.outgoing ?? [] }

    /// Selected incidences entering this vertex.
    public func incomingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { rows[vertex]?.incoming ?? [] }

    /// Number of selected incidences leaving this vertex.
    public func outDegree(of vertex: VertexDescriptor) -> Int { outgoingEdges(of: vertex).count }

    /// Number of selected incidences entering this vertex.
    public func inDegree(of vertex: VertexDescriptor) -> Int { incomingEdges(of: vertex).count }

    /// Adapts a cost defined on the original graph.
    public func costFromBase<Cost>(_ cost: CostDefinition<Base, Cost>) -> CostDefinition<Self, Cost> {
        cost.lifted { $0.base }
    }

    /// Whether this incidence belongs to the forest. Either direction of a symmetric link matches.
    public func contains(edge: EdgeDescriptor) -> Bool where EdgeDescriptor: Equatable {
        guard let source = base.source(of: edge) else { return false }
        return outgoingEdges(of: source).contains(edge)
    }
}

/// A nonempty minimum spanning forest with exactly one component.
///
/// An undirected result has no designated root. Choose one with `rooted(at:)`.
public struct MinimumSpanningTree<Base: IncidenceGraph, Weight: AdditiveArithmetic & Comparable>:
    Tree, VertexListGraph, EdgeListGraph, BidirectionalGraph, EdgeLookupGraph
where Base.VertexDescriptor: Hashable {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor
    private let forest: MinimumSpanningForest<Base, Weight>

    /// Creates a tree from a strategy's selected links and covered vertices.
    ///
    /// Supply the original descriptors and total weight. Returns nil for empty,
    /// disconnected or cyclic selections, or if an endpoint is missing.
    public init?(in graph: Base, vertices: some Sequence<VertexDescriptor>, edges: [EdgeDescriptor], totalWeight: Weight) {
        guard let forest = MinimumSpanningForest(in: graph, vertices: vertices, edges: edges, totalWeight: totalWeight) else { return nil }
        self.init(forest)
    }

    @usableFromInline
    init?(_ forest: MinimumSpanningForest<Base, Weight>) {
        guard forest.treeCount == 1, !forest.hasRunOut else { return nil }
        self.forest = forest
    }

    /// The graph supplying vertex and edge properties.
    public var base: Base { forest.base }

    /// Sum of the selected edge weights.
    public var totalWeight: Weight { forest.totalWeight }

    /// Covered vertices in strategy order.
    public func vertices() -> OrderedSet<VertexDescriptor> { forest.vertices() }

    /// One representative per selected link in acceptance order.
    public func edges() -> [EdgeDescriptor] { forest.edges() }

    /// Number of covered vertices.
    public var vertexCount: Int { forest.vertexCount }

    /// Number of selected links.
    public var edgeCount: Int { forest.edgeCount }

    /// Whether the vertex belongs to the selected component.
    public func contains(vertex: VertexDescriptor) -> Bool { forest.contains(vertex: vertex) }

    /// Whether the incidence belongs to the tree.
    public func contains(edge: EdgeDescriptor) -> Bool where EdgeDescriptor: Equatable { forest.contains(edge: edge) }

    /// Original source of a selected incidence.
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { forest.source(of: edge) }

    /// Original destination of a selected incidence.
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { forest.destination(of: edge) }

    /// Selected incidences leaving this vertex.
    public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { forest.outgoingEdges(of: vertex) }

    /// Selected incidences entering this vertex.
    public func incomingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { forest.incomingEdges(of: vertex) }

    /// Number of selected incidences leaving this vertex.
    public func outDegree(of vertex: VertexDescriptor) -> Int { forest.outDegree(of: vertex) }

    /// Number of selected incidences entering this vertex.
    public func inDegree(of vertex: VertexDescriptor) -> Int { forest.inDegree(of: vertex) }

    /// Adapts a cost defined on the original graph.
    public func costFromBase<Cost>(_ cost: CostDefinition<Base, Cost>) -> CostDefinition<Self, Cost> {
        cost.lifted { $0.base }
    }
}

extension MinimumSpanningForest: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// Preserves the underlying link identity across orientations.
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    /// Whether both orientations of each link are visible.
    public var exposesBothIncidences: Bool { base.exposesBothIncidences }
}

extension MinimumSpanningForest: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}

extension MinimumSpanningForest: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}

extension MinimumSpanningForest: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension MinimumSpanningForest: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge value.
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}
extension MinimumSpanningForest: Sendable where Base: Sendable, VertexDescriptor: Sendable, EdgeDescriptor: Sendable, Weight: Sendable {}
extension MinimumSpanningForest: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

extension MinimumSpanningTree: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// Preserves the underlying link identity across orientations.
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    /// Whether both orientations of each link are visible.
    public var exposesBothIncidences: Bool { base.exposesBothIncidences }
}

extension MinimumSpanningTree: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}

extension MinimumSpanningTree: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}

extension MinimumSpanningTree: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension MinimumSpanningTree: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge value.
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}
extension MinimumSpanningTree: Sendable where Base: Sendable, VertexDescriptor: Sendable, EdgeDescriptor: Sendable, Weight: Sendable {}
extension MinimumSpanningTree: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
