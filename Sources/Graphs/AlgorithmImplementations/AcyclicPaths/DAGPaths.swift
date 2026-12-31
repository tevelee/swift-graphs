#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// Optimizes a route in topological order, including routes with negative edge costs.
    /// A cycle on a source-to-destination route invalidates the query. Other cycles are ignored.
    /// The result is nil if the cost of the best route does not fit the weight type.
    /// - Complexity: O(V + E) time and space over the region reachable from the source.
    public struct DAGPaths<G: IncidenceGraph, Weight: AdditiveArithmetic & Comparable>: ShortestPathAlgorithm, LongestPathAlgorithm
    where G.VertexDescriptor: Hashable {
        /// The cost assigned to each edge.
        public let weight: CostDefinition<G, Weight>
        @usableFromInline var rows: SearchRows<G>?

        /// Creates a strategy that can minimize or maximize the same cost.
        @inlinable
        public init(weight: CostDefinition<G, Weight>) { self.weight = weight }

        /// Finds a minimum-cost route.
        @inlinable
        public func shortestPath(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
            path(from: source, to: destination, in: graph, observation: observation, preferring: { $0 < $1 })
        }

        /// Finds a maximum-cost route.
        @inlinable
        public func longestPath(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
            path(from: source, to: destination, in: graph, observation: observation, preferring: { $0 > $1 })
        }

        @inlinable
        func path(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Event>?,
            preferring better: (RelaxationDistance<Weight>, RelaxationDistance<Weight>) -> Bool
        ) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
            guard let region = RouteRegion(in: graph, from: source, to: destination), !region.order.isEmpty else { return nil }
            let cancellation = GraphCancellation(G.self)
            var labels = DAGPathLabels<G.VertexDescriptor, G.EdgeDescriptor, Weight>()
            let finished = region.propagate(in: graph) { vertex, edge, next in
                observation?.receive(.edgeExamined(edge))
                guard !cancellation.hasRunOut else { return }
                let cost = weight.costToExplore(edge, graph)
                guard !cancellation.hasRunOut else { return }
                labels.relax(edge, from: vertex, to: next, weight: cost, preferring: better)
            }
            return finished ? labels.path(to: destination, cancellation: cancellation) : nil
        }
    }

    extension DAGPaths.Event: Sendable where G.EdgeDescriptor: Sendable {}

    extension ShortestPathAlgorithm where Self: LongestPathAlgorithm {
        /// Minimizes signed costs between the endpoints. A cycle on a route between them makes the result nil.
        ///
        /// Read a signed field with `.value(\.fare)` or count edges with `.unit`.
        @inlinable
        public static func dag<G: IncidenceGraph, W: AdditiveArithmetic & Comparable>(weight: CostDefinition<G, W>) -> Self
        where Self == DAGPaths<G, W>, G.VertexDescriptor: Hashable { .init(weight: weight) }

        /// Minimizes stored costs. Use `.dag(weight:)` to choose a cost. Only cycles on routes between the endpoints matter.
        @_disfavoredOverload
        @inlinable
        public static func dag<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DAGPaths<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension LongestPathAlgorithm {
        /// Maximizes signed costs between the endpoints. A cycle on a route between them makes the result nil.
        ///
        /// Read a signed field with `.value(\.fare)` or count edges with `.unit`.
        @_disfavoredOverload
        @inlinable
        public static func dag<G: IncidenceGraph, W: AdditiveArithmetic & Comparable>(weight: CostDefinition<G, W>) -> Self
        where Self == DAGPaths<G, W>, G.VertexDescriptor: Hashable { .init(weight: weight) }

        /// Maximizes stored costs. Use `.dag(weight:)` to choose a cost. Only cycles on routes between the endpoints matter.
        @_disfavoredOverload
        @inlinable
        public static func dag<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DAGPaths<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }
#endif

// Keep observed calls type-correct long enough to diagnose the missing trait.
#if GRAPHS_USES_TRAITS && !GRAPHS_CONNECTIVITY
    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
#endif
extension DAGPaths {
    /// Each edge considered in topological order.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: EdgeExaminedEvent, HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// An edge was compared with the best route to its destination so far.
        case edgeExamined(G.EdgeDescriptor)
        @inlinable
        public static func examinedEdge(from event: Self) -> G.EdgeDescriptor? {
            switch event { case .edgeExamined(let edge): return edge
            }
        }
    }

    /// Typed selectors for paths in a directed acyclic graph.
    public enum EventCases {
        /// Selects edges considered in topological order.
        public static var edgeExamined: AlgorithmEventCase<Event, G.EdgeDescriptor> { .edgeExamined }
    }
}
