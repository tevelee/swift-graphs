import OrderedCollections

// Function references avoid capturing isolated conformances in sendable storage.
@Sendable
private func equalIncidences<G, E: Equatable>(_: G, _ a: E, _ b: E) -> Bool { a == b }

@Sendable
private func sameLink<G: UndirectedIncidenceGraph>(_ graph: G, _ a: G.EdgeDescriptor, _ b: G.EdgeDescriptor) -> Bool {
    let first = graph.edgeIdentity(of: a)
    guard !graph.hasRunOut else { return false }
    let second = graph.edgeIdentity(of: b)
    return !graph.hasRunOut && first == second
}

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
    @usableFromInline
    typealias Row = (outgoing: [EdgeDescriptor], incoming: [EdgeDescriptor])

    /// The graph supplying vertex and edge properties.
    public let base: Base
    /// Sum of the selected edge weights across all covered components.
    /// The sum must fit the weight type. Partial sums and the rest of the forest have no such limit.
    @inlinable
    public var totalWeight: Weight {
        guard case .finite(let weight) = total else { preconditionFailure("The total weight does not fit the weight type") }
        return weight
    }
    // Infinite when the sum does not fit. A disconnected graph has no tree, whatever its forest weighs.
    @usableFromInline let total: Cost<Weight>
    @usableFromInline let selected: [EdgeDescriptor]
    @usableFromInline let rows: OrderedDictionary<VertexDescriptor, Row>

    // A forest contains at most one incidence for each ordered pair. Keep the
    // selected descriptor so endpoint checks never scan a high-degree row.
    @usableFromInline let incidences: [Pair<VertexDescriptor, VertexDescriptor>: EdgeDescriptor]
    @usableFromInline typealias Matches = @Sendable (Base, EdgeDescriptor, EdgeDescriptor) -> Bool
    @usableFromInline let matches: Matches?

    // Resolve the available identity once. Store a function without capturing
    // the graph or placing an Equatable requirement on custom strategies.
    @usableFromInline
    static func comparison(for graph: Base) -> Matches? {
        func equality<E: Equatable>(_: E.Type) -> Matches? {
            let compare: @Sendable (Base, E, E) -> Bool = equalIncidences
            return compare as? Matches
        }
        if let type = EdgeDescriptor.self as? any Equatable.Type { return equality(type) }
        if let undirected = graph as? any UndirectedIncidenceGraph { return identity(undirected) }
        return nil
    }

    @usableFromInline
    static func identity<G: UndirectedIncidenceGraph>(_ graph: G) -> Matches? {
        let compare: @Sendable (G, G.EdgeDescriptor, G.EdgeDescriptor) -> Bool = sameLink
        return compare as? Matches
    }

    /// Only client graphs without a direct opposite operation need to
    /// identify the selected link while Prim has its destination row open.
    @usableFromInline
    static func reverseMatcher(for graph: Base) -> Matches? {
        guard let view = graph as? any UndirectedIncidenceGraph, view.exposesBothIncidences,
            !(graph is any PairedEdgeList)
        else { return nil }
        return identity(view)
    }

    /// Creates a forest from a strategy's selected links and covered vertices.
    ///
    /// Returns nil for missing endpoints, self-loops, repeated links or cycles.
    /// Supply valid base descriptors and the sum of the selected weights.
    /// - Complexity: Near-linear expected time, plus any scans of destination
    ///   rows needed to recover reverse incidences on custom undirected graphs.
    @inlinable
    public init?(in graph: Base, vertices: some Sequence<VertexDescriptor>, edges: [EdgeDescriptor], totalWeight: Weight) {
        let cancellation = GraphCancellation(Base.self)
        guard !cancellation.hasRunOut else { return nil }
        let covered = UniqueElements(vertices).storage
        var components = DisjointSetForest(count: covered.count)
        for edge in edges {
            guard !cancellation.hasRunOut,
                let source = graph.source(of: edge), !cancellation.hasRunOut,
                let a = covered.firstIndex(of: source), !cancellation.hasRunOut,
                let destination = graph.destination(of: edge), !cancellation.hasRunOut,
                let b = covered.firstIndex(of: destination), !cancellation.hasRunOut
            else { return nil }
            let first = components.root(of: a)
            let second = components.root(of: b)
            guard first != second else { return nil }
            components.joinRoots(first, second)
        }
        self.init(unchecked: graph, vertices: covered, edges: edges, total: RelaxationDistance(totalWeight))
        guard !graph.hasRunOut else { return nil }
    }

    // Built-in strategies have already established acyclicity during selection.
    @inlinable
    init(
        unchecked graph: Base,
        vertices: some Sequence<VertexDescriptor>,
        edges: [EdgeDescriptor],
        total: RelaxationDistance<Weight>,
        reverseEdges: [EdgeDescriptor]? = nil
    ) {
        base = graph
        let cancellation = GraphCancellation(Base.self)
        var rows: OrderedDictionary<VertexDescriptor, Row> = [:]
        if !cancellation.hasRunOut {
            rows.reserveCapacity(vertices.underestimatedCount)
            for vertex in vertices {
                guard !cancellation.hasRunOut else { break }
                rows[vertex] = ([], [])
            }
        }
        var incidences: [Pair<VertexDescriptor, VertexDescriptor>: EdgeDescriptor] = [:]
        let members = cancellation.hasRunOut ? [] : reverseEdges.map { edges + $0 } ?? graph.membershipDescriptors(for: edges)
        incidences.reserveCapacity(members.count)
        for edge in members {
            guard !cancellation.hasRunOut else { break }
            guard let source = graph.source(of: edge), !cancellation.hasRunOut,
                let destination = graph.destination(of: edge), !cancellation.hasRunOut
            else { continue }
            // A forest selects at most one link between two vertices. A reverse
            // row scan can find several indistinguishable copies of that link.
            guard incidences.updateValue(edge, forKey: Pair(source, destination)) == nil else { continue }
            guard !cancellation.hasRunOut else { break }
            rows[source]?.outgoing.append(edge)
            guard !cancellation.hasRunOut else { break }
            rows[destination]?.incoming.append(edge)
        }
        // A cancelled selection cannot certify any component as fully spanned.
        let interrupted = cancellation.hasRunOut
        self.total = interrupted ? .finite(.zero) : total.cost
        selected = interrupted ? [] : edges
        self.rows = interrupted ? [:] : rows
        self.incidences = interrupted ? [:] : incidences
        matches = Self.comparison(for: graph)
    }

    /// Covered vertices in strategy order.
    @inlinable
    public func vertices() -> UniqueElements<VertexDescriptor> { hasRunOut ? [] : UniqueElements(rows.keys) }

    /// One representative per selected link in acceptance order.
    @inlinable
    public func edges() -> [EdgeDescriptor] { hasRunOut ? [] : selected }

    /// Number of covered vertices.
    @inlinable public var vertexCount: Int { hasRunOut ? 0 : rows.count }

    /// Number of selected links.
    @inlinable public var edgeCount: Int { hasRunOut ? 0 : selected.count }

    /// Whether this vertex is covered, including a possible singleton.
    @inlinable
    public func contains(vertex: VertexDescriptor) -> Bool { indexedValue(rows[vertex] != nil, or: false) }

    /// Returns the selected incidence in this direction in expected O(1) time.
    @inlinable public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        indexedValue(incidences[Pair(source, destination)], or: nil)
    }

    @inlinable func endpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
        let cancellation = GraphCancellation(Base.self)
        guard !cancellation.hasRunOut,
            let source = base.source(of: edge), !cancellation.hasRunOut,
            let destination = base.destination(of: edge), !cancellation.hasRunOut,
            let selected = incidences[Pair(source, destination)], !cancellation.hasRunOut,
            matches?(base, selected, edge) != false, !cancellation.hasRunOut
        else { return nil }
        return (source, destination)
    }

    /// The source of a retained incidence. For directed descriptors without
    /// equality, membership can only be checked by the ordered endpoints.
    @inlinable public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { endpoints(of: edge)?.source }

    /// The destination of a retained incidence, using the same membership check as the source.
    @inlinable public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { endpoints(of: edge)?.destination }

    /// Selected incidences leaving this vertex.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { indexedValue(rows[vertex]?.outgoing ?? [], or: []) }

    /// Selected incidences entering this vertex.
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { indexedValue(rows[vertex]?.incoming ?? [], or: []) }

    /// Number of selected incidences leaving this vertex.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { outgoingEdges(of: vertex).count }

    /// Number of selected incidences entering this vertex.
    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { incomingEdges(of: vertex).count }

    /// Adapts a cost defined on the original graph.
    @inlinable
    public func costFromBase<Cost>(_ cost: CostDefinition<Base, Cost>) -> CostDefinition<Self, Cost> {
        cost.lifted { $0.base }
    }

    /// Whether this incidence belongs to the forest. Either direction of a symmetric link matches.
    @inlinable public func contains(edge: EdgeDescriptor) -> Bool where EdgeDescriptor: Equatable {
        endpoints(of: edge) != nil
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
    @usableFromInline let forest: MinimumSpanningForest<Base, Weight>

    /// Creates a tree from a strategy's selected links and covered vertices.
    ///
    /// Supply the original descriptors and total weight. Returns nil for empty,
    /// disconnected or cyclic selections, or if an endpoint is missing.
    @inlinable
    public init?(in graph: Base, vertices: some Sequence<VertexDescriptor>, edges: [EdgeDescriptor], totalWeight: Weight) {
        guard let forest = MinimumSpanningForest(in: graph, vertices: vertices, edges: edges, totalWeight: totalWeight) else { return nil }
        self.init(forest)
    }

    @inlinable
    init?(_ forest: MinimumSpanningForest<Base, Weight>) {
        guard forest.treeCount == 1, !forest.hasRunOut else { return nil }
        self.forest = forest
    }

    /// The graph supplying vertex and edge properties.
    @inlinable public var base: Base { forest.base }

    /// Sum of the selected edge weights.
    @inlinable public var totalWeight: Weight { forest.totalWeight }

    /// Covered vertices in strategy order.
    @inlinable
    public func vertices() -> UniqueElements<VertexDescriptor> { forest.vertices() }

    /// One representative per selected link in acceptance order.
    @inlinable
    public func edges() -> [EdgeDescriptor] { forest.edges() }

    /// Number of covered vertices.
    @inlinable public var vertexCount: Int { forest.vertexCount }

    /// Number of selected links.
    @inlinable public var edgeCount: Int { forest.edgeCount }

    /// Whether the vertex belongs to the selected component.
    @inlinable
    public func contains(vertex: VertexDescriptor) -> Bool { forest.contains(vertex: vertex) }

    /// Whether the incidence belongs to the tree.
    @inlinable public func contains(edge: EdgeDescriptor) -> Bool where EdgeDescriptor: Equatable { forest.contains(edge: edge) }

    /// Returns the selected incidence in this direction in expected O(1) time.
    @inlinable public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        forest.edge(from: source, to: destination)
    }

    /// Original source of a selected incidence.
    @inlinable public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { forest.source(of: edge) }

    /// Original destination of a selected incidence.
    @inlinable public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { forest.destination(of: edge) }

    /// Selected incidences leaving this vertex.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { forest.outgoingEdges(of: vertex) }

    /// Selected incidences entering this vertex.
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { forest.incomingEdges(of: vertex) }

    /// Number of selected incidences leaving this vertex.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { forest.outDegree(of: vertex) }

    /// Number of selected incidences entering this vertex.
    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { forest.inDegree(of: vertex) }

    /// Adapts a cost defined on the original graph.
    @inlinable
    public func costFromBase<Cost>(_ cost: CostDefinition<Base, Cost>) -> CostDefinition<Self, Cost> {
        cost.lifted { $0.base }
    }
}

extension MinimumSpanningForest: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// Preserves the underlying link identity across orientations.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    /// Whether both orientations of each link are visible.
    @inlinable public var exposesBothIncidences: Bool { base.exposesBothIncidences }
}

extension MinimumSpanningForest: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}

extension MinimumSpanningForest: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}

extension MinimumSpanningForest: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension MinimumSpanningForest: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge value.
    @inlinable
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}
extension MinimumSpanningForest: Sendable where Base: Sendable, VertexDescriptor: Sendable, EdgeDescriptor: Sendable, Weight: Sendable {}
extension MinimumSpanningForest: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

extension MinimumSpanningTree: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// Preserves the underlying link identity across orientations.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    /// Whether both orientations of each link are visible.
    @inlinable public var exposesBothIncidences: Bool { base.exposesBothIncidences }
}

extension MinimumSpanningTree: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}

extension MinimumSpanningTree: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}

extension MinimumSpanningTree: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension MinimumSpanningTree: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge value.
    @inlinable
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}
extension MinimumSpanningTree: Sendable where Base: Sendable, VertexDescriptor: Sendable, EdgeDescriptor: Sendable, Weight: Sendable {}
extension MinimumSpanningTree: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
