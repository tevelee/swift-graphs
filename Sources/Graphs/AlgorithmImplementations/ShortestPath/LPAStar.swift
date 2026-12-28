#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension IncrementalPathAlgorithm {
    /// Lifelong Planning A* keeps the start fixed. Use `moveGoal(to:)` on the planner.
    /// Requires incoming and outgoing edges.
    ///
    /// Supply a nonnegative, consistent lower bound from each vertex to the current
    /// goal. It must be zero at the goal and remain valid after cost changes.
    @inlinable
    public static func lpaStar<G, W>(weight: CostDefinition<G, W>, heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)? = nil) -> Self
    where Self == LPAStar<G, W> {
        .init(weight: weight, heuristic: heuristic)
    }

    /// Uses stored costs and keeps the start fixed. Use `moveGoal(to:)` on the planner.
    /// Requires incoming and outgoing edges.
    ///
    /// Equivalent to passing `weight: .value`.
    @_disfavoredOverload
    @inlinable
    public static func lpaStar<G: EdgeValuedGraph>(heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> G.Payload.Distance)? = nil) -> Self
    where Self == LPAStar<G, G.Payload>, G.Payload: NonnegativeWeight {
        .init(weight: .value, heuristic: heuristic)
    }
}

/// Forward incremental search. Floating-point distances use a zero heuristic.
/// Observers see each repaired vertex.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public struct LPAStar<G: BidirectionalGraph, W: NonnegativeWeight>: IncrementalPathAlgorithm
where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
    public typealias Graph = G
    public typealias Event = RouteSearchEvent<G.VertexDescriptor>
    @usableFromInline let weight: CostDefinition<G, W>
    @usableFromInline let heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)?

    /// Configures Lifelong Planning A* for a fixed start and a movable goal.
    ///
    /// - Parameters:
    ///   - weight: The original cost of each traversable edge.
    ///   - heuristic: A nonnegative, consistent lower bound from a vertex to the current goal.
    ///     It must be zero at the goal and remain valid after cost changes. Omitting it or
    ///     using floating-point distances selects a zero heuristic.
    @inlinable
    public init(weight: CostDefinition<G, W>, heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)? = nil) {
        self.weight = weight
        self.heuristic = heuristic
    }

    /// Builds a session that reuses distances from the original start.
    @inlinable
    public func planner(
        from start: G.VertexDescriptor,
        to goal: G.VertexDescriptor,
        in graph: G,
        observation: AlgorithmObservation<Event>?
    ) -> LPAStarPlanner<G, W> {
        // Reversing the graph makes the reverse repair engine propagate from the source.
        let reverse = DStarLitePlanner<ReversedGraphView<G>, W>(
            start: goal,
            goal: start,
            graph: graph.reversed(),
            weight: weight.lifted(through: \.base),
            heuristic: heuristic.map { estimate in { goal, vertex in estimate(vertex, goal) } },
            observation: observation,
            accumulatingForward: true
        )
        return LPAStarPlanner(reverse)
    }
}

/// A mutable LPA* session. Keep topology stable and apply cost updates through this session.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public final class LPAStarPlanner<G: BidirectionalGraph, W: NonnegativeWeight> where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
    @usableFromInline let reverse: DStarLitePlanner<ReversedGraphView<G>, W>
    @inlinable
    init(_ reverse: DStarLitePlanner<ReversedGraphView<G>, W>) { self.reverse = reverse }
    /// Retargets the search without losing previously repaired prefixes.
    @inlinable
    public func moveGoal(to vertex: G.VertexDescriptor) { reverse.moveStart(to: vertex) }
    /// Changes the cost of a directed edge, or blocks it with nil.
    @inlinable
    public func setCost(_ cost: W?, for edge: G.EdgeDescriptor) { reverse.setCost(cost, for: edge) }
    /// Removes a cost override.
    @inlinable
    public func restoreCost(for edge: G.EdgeDescriptor) { reverse.restoreCost(for: edge) }
    /// Repairs affected distances as far as the current goal.
    @inlinable
    public func distance() -> W.Distance? { reverse.distance() }
    /// Returns a route in the original direction, preserving original edge identities.
    @inlinable
    public func path() -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
        guard let path = reverse.path() else { return nil }
        return GraphPath(source: path.destination, destination: path.source, vertices: Array(path.vertices.reversed()), edges: Array(path.edges.reversed()))
    }
}
