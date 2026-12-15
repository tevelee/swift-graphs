#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Returns the minimum cost to each reachable vertex for integer edge weights in the given bound.
        @inlinable
        public func shortestDistances(
            from source: VertexDescriptor,
            maximumEdgeWeight: Int,
            weight: (EdgeDescriptor) -> Int
        ) -> [VertexDescriptor: Int] {
            shortestDistances(
                from: source,
                maximumEdgeWeight: maximumEdgeWeight,
                storingIn: SparsePropertyMap<VertexDescriptor, Int>(),
                weight: weight
            ).values
        }
    }

    extension IncidenceGraph {
        /// Minimum distances for edges with integer weights in `0...maximumEdgeWeight`.
        ///
        /// Dial's algorithm groups the frontier by distance in a circular array of buckets.
        /// Use a small upper bound and a map initially containing nil at every vertex.
        /// Distances must fit in an Int. Unreachable vertices keep their initial nil value.
        /// - Complexity: O(E + V × (W + 1)) time and O(E + V + W) space for maximum weight W.
        @inlinable
        public func shortestDistances<Map: MutablePropertyMap>(
            from source: VertexDescriptor,
            maximumEdgeWeight: Int,
            storingIn emptyMap: Map,
            weight: (EdgeDescriptor) -> Int
        ) -> Map where Map.Key == VertexDescriptor, Map.Value == Int? {
            var distances = emptyMap
            shortestDistances(from: source, maximumEdgeWeight: maximumEdgeWeight, storingIn: &distances, weight: weight)
            return distances
        }

        /// Writes minimum costs for bounded integer weights into a map initially containing nil at every vertex.
        @inlinable
        public func shortestDistances<Map: MutablePropertyMap>(
            from source: VertexDescriptor,
            maximumEdgeWeight: Int,
            storingIn distances: inout Map,
            weight: (EdgeDescriptor) -> Int
        ) where Map.Key == VertexDescriptor, Map.Value == Int? {
            DialShortestDistances<Self>.run(
                from: source,
                in: self,
                maximumEdgeWeight: maximumEdgeWeight,
                storingIn: &distances,
                weight: weight,
                observation: nil
            )
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Uses Dial's buckets for integer edge costs in `0...maximumEdgeWeight`.
        @inlinable
        public static func dial<Graph>(maximumEdgeWeight: Int, weight: CostDefinition<Graph, Int>) -> Self
        where Self == DialShortestDistances<Graph> {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Uses a deque for costs restricted to zero and one.
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> Self where Self == DialShortestDistances<G> {
            .init(binaryWeight: weight)
        }
    }

    /// Dial's shortest-distance algorithm for small, bounded, nonnegative integer weights.
    /// The supplied vertex map also tracks tentative distances. Vertex descriptors need no hashing.
    public struct DialShortestDistances<Graph: IncidenceGraph>: ShortestDistancesAlgorithm {
        public typealias Distance = Int

        /// An event emitted when a distance is settled or improved.
        public enum Event {
            /// The distance to this vertex is final.
            case vertexExamined(Graph.VertexDescriptor)
            /// This edge improved the distance to its destination.
            case edgeRelaxed(EdgeRelaxation<Graph.EdgeDescriptor, Int>)
        }

        /// The inclusive upper bound for the cost of any edge.
        public let maximumEdgeWeight: Int
        /// The cost of traversing each edge.
        public let weight: CostDefinition<Graph, Int>

        @usableFromInline let useDeque: Bool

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
            Self.run(
                from: source,
                in: graph,
                maximumEdgeWeight: maximumEdgeWeight,
                storingIn: &distances,
                weight: { weight.costToExplore($0, graph) },
                observation: observation,
                useDeque: useDeque
            )
            return !graph.hasRunOut
        }

        // The closure-based overload can borrow its weight provider for the duration of a query.
        @inlinable
        static func run<Map: MutablePropertyMap<Graph.VertexDescriptor, Int?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            maximumEdgeWeight: Int,
            storingIn distances: inout Map,
            weight: (Graph.EdgeDescriptor) -> Int,
            observation: AlgorithmObservation<Event>?,
            useDeque: Bool = false
        ) {
            var frontier = BoundedFrontier<Graph.VertexDescriptor>(maximum: maximumEdgeWeight, useDeque: useDeque)
            distances[source] = 0
            frontier.insert(source, at: 0)
            while frontier.advance(in: graph, distances: &distances, weight: weight, observation: observation, predecessor: { _, _, _ in }) != nil {}
            if graph.hasRunOut {
                while let pending = frontier.next(in: distances) { distances[pending.vertex] = nil }
            }
        }
    }

    extension DialShortestDistances.Event: VertexExaminedEvent, EdgeRelaxedEvent {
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
