/// Saved tied routes paired with the original graph. The result retains the graph
/// without copying its rows or running another search. Keep the graph and costs
/// unchanged while using the result, including during lazy enumeration.
public struct BoundPathsWithAllPredecessors<Base: IncidenceGraph, Weight: AdditiveArithmetic & Comparable>
where Base.VertexDescriptor: Hashable {
    @usableFromInline let graph: Base
    @usableFromInline let saved: ShortestPathsWithAllPredecessors<Base.VertexDescriptor, Base.EdgeDescriptor, Weight>

    /// Creates a result from a manually constructed row and its original graph.
    /// Graph queries already return this type. Keep shared topology and costs stable.
    @inlinable
    public init(graph: Base, saved: ShortestPathsWithAllPredecessors<Base.VertexDescriptor, Base.EdgeDescriptor, Weight>) {
        self.graph = graph
        self.saved = saved
    }

    /// The saved data without the graph. Use this to retain just the labels and predecessors.
    @inlinable public var unbound: ShortestPathsWithAllPredecessors<Base.VertexDescriptor, Base.EdgeDescriptor, Weight> { saved }

    /// The recorded costs, including infinite labels for listed unreachable vertices.
    @inlinable public var distances: [Base.VertexDescriptor: Cost<Weight>] { saved.distances }

    /// The original predecessor edges, sharing storage with the saved row.
    @inlinable public var predecessors: [Base.VertexDescriptor: [Base.EdgeDescriptor]] { saved.predecessors }

    /// The starting vertex shared by all routes.
    @inlinable public var source: Base.VertexDescriptor { saved.source }

    /// Whether the search finished and retained its labels and predecessors.
    @inlinable public var isComplete: Bool { saved.isComplete }

    /// Reads the saved cost. Missing labels and interrupted lookups return nil.
    @inlinable
    public func distance(to vertex: Base.VertexDescriptor) -> Cost<Weight>? {
        graph.indexedValue(saved.distance(to: vertex), or: nil)
    }

    /// Whether a finite cost was saved. An interrupted lookup returns false.
    @inlinable
    public func hasPath(to vertex: Base.VertexDescriptor) -> Bool {
        distance(to: vertex)?.finiteValue != nil
    }

    /// Follows the first optimal predecessor at each step.
    @inlinable
    public func path(to vertex: Base.VertexDescriptor) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        saved.path(to: vertex, in: graph)
    }

    /// Reconstructs one vertex-simple route at a time. Parallel edges remain distinct.
    @inlinable
    public func paths(to vertex: Base.VertexDescriptor) -> AnySequence<GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>> {
        saved.paths(to: vertex, in: graph)
    }

    /// Collects every tied route. Use `paths(to:)` to read a prefix instead.
    @inlinable
    public func allPaths(to vertex: Base.VertexDescriptor) -> [GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>] {
        saved.allPaths(to: vertex, in: graph)
    }

    /// Counts tied routes under the original cost rule. Returns zero for an unreachable vertex
    /// and nil for a missing label, invalid predecessor, interruption or fixed-width overflow.
    /// - Complexity: Expected O(V + E) over acyclic predecessors. Zero-cost cycles can take exponential time.
    @inlinable
    public func pathCount<Count: Numeric>(to vertex: Base.VertexDescriptor, as type: Count.Type = Int.self) -> Count? {
        saved.pathCount(to: vertex, in: graph, as: type)
    }
}

extension BoundPathsWithAllPredecessors {
    /// A closest matching vertex with a finite saved cost. Ties may resolve in any order.
    /// Returns nil for no match, an incomplete search or a cancelled lookup.
    /// - Complexity: One scan of the saved labels without reading edges.
    @inlinable
    public func closestVertex(where matches: (Base.VertexDescriptor) -> Bool) -> Base.VertexDescriptor? {
        saved.distances.closestFiniteMatch(where: matches, cancellation: GraphCancellation(Base.self))?.vertex
    }

    /// The least finite cost among matching vertices, or nil if no answer is available.
    /// - Complexity: One scan of the saved labels without reading edges.
    @inlinable
    public func shortestDistance(where matches: (Base.VertexDescriptor) -> Bool) -> Weight? {
        saved.distances.closestFiniteMatch(where: matches, cancellation: GraphCancellation(Base.self))?.distance
    }

    /// Follows the first optimal predecessors to a closest finite match.
    /// Equal-cost destinations may resolve in any order.
    /// - Complexity: One scan of the saved labels followed by a walk of the chosen route.
    @inlinable
    public func shortestPath(where matches: (Base.VertexDescriptor) -> Bool) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        saved.shortestPath(where: matches, in: graph)
    }
}

extension BoundPathsWithAllPredecessors where Base.EdgeDescriptor: Hashable {
    /// Restricts the bound graph to the saved optimal predecessors leading to this vertex.
    /// Zero-cost cycles remain visible. Returns nil for an unreachable target, an incomplete
    /// search, an invalid predecessor or a cancelled lookup.
    /// - Complexity: Linear in the visited predecessor region without enumerating routes.
    @inlinable
    public func predecessorSubgraph(to destination: Base.VertexDescriptor) -> FilteredGraphView<Base>? {
        saved.predecessorSubgraph(to: destination, in: graph)
    }
}

extension BoundPathsWithAllPredecessors: Sendable
where Base: Sendable, Base.VertexDescriptor: Sendable, Base.EdgeDescriptor: Sendable, Weight: Sendable {}
