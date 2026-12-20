#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    extension IncrementalPathAlgorithm {
        /// Lifelong Planning A* keeps a fixed start. The optional consistent lower bound
        /// estimates cost from each vertex to the goal, including after cost changes.
        public static func lpaStar<G, W>(weight: CostDefinition<G, W>, heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)? = nil) -> Self
        where Self == LifelongPlanningAStar<G, W> {
            .init(weight: weight, heuristic: heuristic)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        public static func lpaStar<G: EdgeValuedGraph>(heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> G.Payload)? = nil) -> Self
        where Self == LifelongPlanningAStar<G, Nonnegative<G.Payload>>, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .nonnegative(.value), heuristic: heuristic)
        }
    }

    /// Forward incremental search. Floating-point distances use a zero heuristic.
    /// Observers see each repaired vertex.
    public struct LifelongPlanningAStar<G: BidirectionalGraph, W: NonnegativeWeight>: IncrementalPathAlgorithm
    where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        public typealias Graph = G
        public typealias Event = RouteSearchEvent<G.VertexDescriptor>
        let weight: CostDefinition<G, W>
        let heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)?

        /// Builds a session that reuses distances from the original start.
        public func planner(
            from start: G.VertexDescriptor,
            to goal: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Event>?
        ) -> LifelongPlanningPlanner<G, W> {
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
            return LifelongPlanningPlanner(reverse)
        }
    }

    /// A mutable LPA* session. Keep topology stable and apply cost updates through this session.
    public final class LifelongPlanningPlanner<G: BidirectionalGraph, W: NonnegativeWeight> where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        private let reverse: DStarLitePlanner<ReversedGraphView<G>, W>
        init(_ reverse: DStarLitePlanner<ReversedGraphView<G>, W>) { self.reverse = reverse }
        /// Retargets the search without losing previously repaired prefixes.
        public func moveGoal(to vertex: G.VertexDescriptor) { reverse.moveStart(to: vertex) }
        /// Changes the cost of a directed edge, or blocks it with nil.
        public func setCost(_ cost: W?, for edge: G.EdgeDescriptor) { reverse.setCost(cost, for: edge) }
        /// Removes a cost override.
        public func restoreCost(for edge: G.EdgeDescriptor) { reverse.restoreCost(for: edge) }
        /// Repairs affected distances as far as the current goal.
        public func distance() -> W.Distance? { reverse.distance() }
        /// Returns a route in the original direction, preserving original edge identities.
        public func path() -> Path<G.VertexDescriptor, G.EdgeDescriptor>? {
            guard let path = reverse.path() else { return nil }
            return Path(source: path.destination, destination: path.source, vertices: Array(path.vertices.reversed()), edges: Array(path.edges.reversed()))
        }
    }
#endif
