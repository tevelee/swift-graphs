/// Progress of a route search or an incremental repair.
#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
#endif
#if hasAttribute(nonexhaustive)
    @nonexhaustive
#endif
public enum RouteSearchEvent<Vertex>: VertexExaminedEvent, HasEventCases {
    /// Selectors shared by route searches and incremental repairs.
    public enum Cases {
        /// Selects each examination, including repeated visits.
        public static var vertexExamined: AlgorithmEventCase<RouteSearchEvent, Vertex> { .vertexExamined }
    }

    /// The search examined this vertex. A vertex may be examined more than once.
    case vertexExamined(Vertex)

    /// Selects the examined vertex for an observation.
    @inlinable
    public static func examinedVertex(from event: Self) -> Vertex? {
        switch event {
            case .vertexExamined(let vertex): return vertex
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension RouteSearchEvent: Sendable where Vertex: Sendable {}

    extension ShortestPathAlgorithm {
        /// Finds a minimum-hop path by expanding the smaller of two complete BFS frontiers.
        @inlinable
        public static func bidirectionalBFS<G>() -> Self where Self == BidirectionalBreadthFirstSearch<G> { .init() }

        /// Maximizes the smallest edge capacity along a path. Signed values are supported.
        @inlinable
        public static func widest<G, W>(weight: CostDefinition<G, W>) -> Self where Self == BottleneckPath<G, W> {
            .init(weight: weight, maximize: true)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func widest<G: EdgeValuedGraph>() -> Self where Self == BottleneckPath<G, G.Payload> {
            .init(weight: .value, maximize: true)
        }

        /// Minimizes the largest edge cost along a path. Signed values are supported.
        @inlinable
        public static func minimax<G, W>(weight: CostDefinition<G, W>) -> Self where Self == BottleneckPath<G, W> {
            .init(weight: weight, maximize: false)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func minimax<G: EdgeValuedGraph>() -> Self where Self == BottleneckPath<G, G.Payload> {
            .init(weight: .value, maximize: false)
        }
    }

    /// A directed, unweighted search in O(V + E) time and O(V) space.
    /// Observers receive each expanded vertex in forward or reverse search order.
    public struct BidirectionalBreadthFirstSearch<G: BidirectionalGraph>: ShortestPathAlgorithm, Sendable where G.VertexDescriptor: Hashable {
        public typealias Graph = G
        public typealias Event = RouteSearchEvent<G.VertexDescriptor>
        @usableFromInline
        typealias Vertex = G.VertexDescriptor
        @usableFromInline
        typealias Edge = G.EdgeDescriptor

        @inlinable
        init() {}

        @usableFromInline
        struct Layer {
            @usableFromInline var frontier: [Vertex]
            // Membership means discovered. Only the root has no parent.
            @usableFromInline var parents: [Vertex: (vertex: Vertex, edge: Edge)?]
            @inlinable
            init(_ root: Vertex) {
                frontier = [root]
                parents = [root: nil]
            }

            @inlinable
            mutating func expand(
                in graph: some IncidenceGraph<Vertex, Edge>,
                meeting other: Layer,
                observation: AlgorithmObservation<Event>?
            ) -> Vertex? {
                let cancellation = GraphCancellation(type(of: graph))
                var next: [Vertex] = []
                for vertex in frontier {
                    guard !cancellation.hasRunOut else { return nil }
                    observation?.receive(.vertexExamined(vertex))
                    guard !cancellation.hasRunOut else { return nil }
                    for edge in cancellation.elements(graph.outgoingEdges(of: vertex)) {
                        guard let end = graph.destination(of: edge), !cancellation.hasRunOut,
                            !parents.keys.contains(end), !cancellation.hasRunOut
                        else { continue }
                        parents[end] = (vertex, edge)
                        guard !cancellation.hasRunOut else { return nil }
                        if other.parents.keys.contains(end) { return end }
                        next.append(end)
                    }
                }
                frontier = next
                return nil
            }
        }

        /// Joins the two search trees at their first intersection, preserving the original edge descriptors.
        @inlinable
        public func shortestPath(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
            let cancellation = GraphCancellation(G.self)
            guard !cancellation.hasRunOut else { return nil }
            let same = source == destination
            guard !cancellation.hasRunOut else { return nil }
            if same { return GraphPath(source: source, destination: destination, vertices: [source], edges: []) }
            var front = Layer(source)
            var back = Layer(destination)
            let reverse = ReversedGraphView(base: graph)
            while !front.frontier.isEmpty && !back.frontier.isEmpty && !cancellation.hasRunOut {
                let join =
                    front.frontier.count <= back.frontier.count
                    ? front.expand(in: graph, meeting: back, observation: observation)
                    : back.expand(in: reverse, meeting: front, observation: observation)
                guard let join else { continue }
                return GraphPath(
                    from: source,
                    to: destination,
                    meetingAt: join,
                    cancellation: cancellation,
                    forward: { front.parents[$0, default: nil] },
                    backward: { back.parents[$0, default: nil] }
                )
            }
            return nil
        }
    }

    /// Label-setting search for an extremal edge value. Extension can only worsen a path's
    /// bottleneck, so one best label per vertex suffices. Observers receive settled vertices.
    public struct BottleneckPath<G: IncidenceGraph, Weight: Comparable>: ShortestPathAlgorithm where G.VertexDescriptor: Hashable {
        public typealias Graph = G
        public typealias Event = RouteSearchEvent<G.VertexDescriptor>
        @usableFromInline let weight: CostDefinition<G, Weight>
        @usableFromInline let maximize: Bool

        @inlinable
        init(weight: CostDefinition<G, Weight>, maximize: Bool) {
            self.weight = weight
            self.maximize = maximize
        }

        @usableFromInline
        struct Rank: Comparable {
            @usableFromInline let value: Weight
            @usableFromInline let maximize: Bool

            @inlinable
            init(value: Weight, maximize: Bool) {
                self.value = value
                self.maximize = maximize
            }

            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool {
                lhs.maximize ? lhs.value > rhs.value : lhs.value < rhs.value
            }
        }

        /// Returns one optimal path or nil if no path exists. The empty path wins at the source.
        @inlinable
        public func shortestPath(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
            let cancellation = GraphCancellation(G.self)
            var labels = SparsePropertyMap<G.VertexDescriptor, Rank>()
            var parents = SparsePropertyMap<G.VertexDescriptor, G.EdgeDescriptor>()
            var queue = HeapFrontier<G.VertexDescriptor, Rank>()
            // The empty prefix has no bottleneck. This avoids numeric sentinels.
            var vertex = source
            while !cancellation.hasRunOut {
                observation?.receive(.vertexExamined(vertex))
                guard !cancellation.hasRunOut else { return nil }
                if vertex == destination {
                    let path = GraphPath(from: source, to: destination, in: graph, predecessor: { parents[$0] })
                    return cancellation.hasRunOut ? nil : path
                }
                let prefix = labels[vertex]
                queue.relax(
                    along: graph.outgoingEdges(of: vertex),
                    in: graph,
                    distances: &labels,
                    cancellation: cancellation,
                    candidate: { edge, next in
                        guard next != source else { return nil }
                        let rank = Rank(value: weight.costToExplore(edge, graph), maximize: maximize)
                        return max(prefix ?? rank, rank)
                    },
                    improved: { edge, next, _ in parents[next] = edge },
                    unchanged: { _, _, _ in }
                )
                guard let next = queue.next(in: labels, cancellation: cancellation) else { break }
                vertex = next.vertex
            }
            return nil
        }
    }
#endif
