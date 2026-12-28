#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension CostDefinition where Graph: EdgeValuedGraph, Graph.Payload: BinaryInteger, Cost == Int {
        // Every valid cost fits the frontier's Int bound. Convert only the edge being relaxed.
        @inlinable
        static var integerValue: Self { .value { Int($0) } }
    }

    extension ShortestDistancesAlgorithm {
        /// Assign each edge an `Int` cost in `0...maximumEdgeWeight`, for example `.value(\.minutes)`.
        @inlinable
        public static func dial<Graph>(maximumEdgeWeight: Int, weight: CostDefinition<Graph, Int>) -> Self
        where Self == Dial<Graph> {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Reads stored integers in `0...maximumEdgeWeight`. For labels or records, use `.dial(maximumEdgeWeight:weight:)`. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func dial<Graph: EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self where Self == Dial<Graph>, Graph.Payload: BinaryInteger {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .integerValue)
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Assign each edge an `Int` cost of zero or one, for example `.value { $0 == "toll" ? 1 : 0 }`.
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> Self where Self == Dial<G> {
            .init(binaryWeight: weight)
        }

        /// Reads stored integer zeros and ones. For labels or records, use `.zeroOneBFS(weight:)`. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self where Self == Dial<G>, G.Payload: BinaryInteger {
            .init(binaryWeight: .integerValue)
        }
    }

    /// Dial's shortest-distance algorithm for small, bounded, nonnegative integer weights.
    /// The supplied vertex map also tracks tentative distances. Vertex descriptors need no hashing.
    public struct Dial<Graph: IncidenceGraph>: ShortestDistancesAlgorithm {
        public typealias Distance = Int

        /// An event emitted when a distance is settled or improved.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// The distance to this vertex is final.
            case vertexExamined(Graph.VertexDescriptor)
            /// This edge improved the distance to its destination.
            case edgeRelaxed(EdgeRelaxation<Graph.EdgeDescriptor, Int>)
        }

        /// Typed selectors for Dial and 0–1 BFS.
        public enum EventCases {
            /// Selects vertices as their distances become final.
            public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> { .vertexExamined }

            /// Selects edges that improved a distance and the new cost.
            public static var edgeRelaxed: AlgorithmEventCase<Event, EdgeRelaxation<Graph.EdgeDescriptor, Int>> { .edgeRelaxed }
        }

        /// The inclusive upper bound for the cost of any edge.
        public let maximumEdgeWeight: Int
        /// The cost of traversing each edge.
        public let weight: CostDefinition<Graph, Int>

        @usableFromInline let useDeque: Bool
        @usableFromInline var rows: SearchRows<Graph>?

        @usableFromInline init(binaryWeight: CostDefinition<Graph, Int>) {
            maximumEdgeWeight = 1
            weight = binaryWeight
            useDeque = true
        }

        /// Creates a strategy with a small edge weight bound. All path distances must fit in an Int.
        @inlinable
        public init(maximumEdgeWeight: Int, weight: CostDefinition<Graph, Int>) {
            self.useDeque = false
            self.maximumEdgeWeight = maximumEdgeWeight
            self.weight = weight
        }

        /// Returns the supplied map with distances computed using bounded integer edge costs.
        @inlinable
        public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Int?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn emptyMap: Map,
            observation: AlgorithmObservation<Event>?
        ) -> Map {
            var distances = emptyMap
            shortestDistances(from: source, in: graph, storingIn: &distances, observation: observation)
            return distances
        }

        @inlinable
        @discardableResult
        public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Int?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return false }
            var frontier = BoundedFrontier<Graph.VertexDescriptor>(maximum: maximumEdgeWeight, useDeque: useDeque, cancellation: cancellation)
            distances[source] = 0
            frontier.insert(source, at: 0)
            while frontier.advance(
                in: graph,
                rows: rows,
                distances: &distances,
                weight: { weight.costToExplore($0, graph) },
                observation: observation,
                predecessor: { _, _, _ in }
            ) != nil {}
            return frontier.finish(in: &distances, cancellation: cancellation)
        }
    }

    extension Dial.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

    extension Dial: ReplayingRowStrategy, RowListingStrategy, ReplayingSearch, StreamingRowStrategy where Graph.VertexDescriptor: Hashable {}

    extension Dial.Event: VertexExaminedEvent, EdgeRelaxedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func relaxation(from event: Self) -> EdgeRelaxation<Graph.EdgeDescriptor, Int>? {
            guard case .edgeRelaxed(let relaxation) = event else { return nil }
            return relaxation
        }
    }
#endif
