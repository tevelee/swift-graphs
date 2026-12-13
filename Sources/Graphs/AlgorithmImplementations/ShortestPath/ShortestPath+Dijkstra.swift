#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathUntilAlgorithm {
        /// Creates a Dijkstra shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Dijkstra shortest path algorithm instance.
        @inlinable
        public static func dijkstra<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == DijkstraShortestPathAlgorithm<Graph, EdgeWeight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    extension ShortestDistanceAlgorithm {
        /// Searches for the closest goal using nonnegative edge costs.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph, EdgeWeight: NonnegativeWeight>(weight: CostDefinition<Graph, EdgeWeight>) -> Self
        where Self == DijkstraShortestPathAlgorithm<Graph, EdgeWeight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    extension ShortestPathAlgorithm {
        /// Creates a Dijkstra shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Dijkstra shortest path algorithm instance.
        @inlinable
        public static func dijkstra<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == DijkstraShortestPathAlgorithm<Graph, EdgeWeight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    /// A Dijkstra shortest path algorithm implementation.
    ///
    /// Distance queries use the supplied vertex map to record each improvement. Graphs with
    /// hashable vertices also support path reconstruction and condition-based search.
    ///
    /// - Complexity: O((V + E) log V) where V is the number of vertices and E is the number of edges
    public struct DijkstraShortestPathAlgorithm<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    > {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance

        /// An event emitted while Dijkstra's algorithm runs.
        public enum Event {
            /// A vertex was removed from the priority queue for examination.
            case vertexExamined(Graph.VertexDescriptor)
            /// An outgoing edge was examined.
            case edgeExamined(Graph.EdgeDescriptor)
            /// An edge improved its destination's distance.
            case edgeRelaxed(EdgeRelaxation<Graph.EdgeDescriptor, Weight>)
            /// An edge did not improve its destination's distance.
            case edgeNotRelaxed(Graph.EdgeDescriptor)
            /// A vertex and all of its outgoing edges were finished.
            case vertexFinished(Graph.VertexDescriptor)
        }

        /// The cost definition for edge weights.
        public var weight: CostDefinition<Graph, EdgeWeight> { configuration.weight }
        @usableFromInline var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>

        /// Creates a new Dijkstra shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(weight: CostDefinition<Graph, EdgeWeight>) {
            self.configuration = .init(weight)
        }
    }

    extension DijkstraShortestPathAlgorithm: ShortestPathAlgorithm, ShortestPathUntilAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Finds the shortest path from source until a condition is met using Dijkstra's algorithm.
        ///
        /// - Parameters:
        ///   - source: The source vertex
        ///   - condition: The condition that determines when to stop
        ///   - graph: The graph to search in
        ///   - observation: An optional observation of the algorithm progress
        /// - Returns: The shortest path to the first vertex that satisfies the condition, if one exists
        @inlinable
        public func shortestPath(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            guard let result = firstGoal(from: source, until: condition, in: graph, observation: observation) else { return nil }
            return result.shortestPath(to: result.currentVertex, in: graph)
        }

        @inlinable
        func firstGoal(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Dijkstra<Graph, EdgeWeight>.Result? {
            var search = Dijkstra(on: graph, from: source, edgeWeight: weight)
            search.configuration = configuration
            return IteratorSequence(search.makeIterator(observation: observation)).first { isGoal($0.currentVertex) }
        }
    }

    extension DijkstraShortestPathAlgorithm: ShortestPathWithDistanceAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Reconstructs the path and reads the accumulated distance at the same goal visit.
        public func shortestPathWithDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> (path: Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>, distance: Weight)? {
            guard let result = firstGoal(from: source, until: isGoal, in: graph, observation: observation),
                let path = result.shortestPath(to: result.currentVertex, in: graph)
            else { return nil }
            return (path, result.currentDistance())
        }
    }

    extension DijkstraShortestPathAlgorithm: ShortestDistanceAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Returns the travel cost at the first goal reached by the search.
        @inlinable
        public func shortestDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Weight? {
            firstGoal(from: source, until: isGoal, in: graph, observation: observation)?.currentDistance()
        }
    }

    extension DijkstraShortestPathAlgorithm: AlgorithmObserving {}

    extension SingleSourceShortestPathAlgorithm {
        /// Saves Dijkstra's distances and predecessor edges for repeated path queries from one source.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph: IncidenceGraph & VertexListGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == DijkstraShortestPathAlgorithm<Graph, EdgeWeight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    extension DijkstraShortestPathAlgorithm: SingleSourceShortestPathAlgorithm where Graph: VertexListGraph, Graph.VertexDescriptor: Hashable {
        /// Saves a distance for every listed vertex and the incoming edge of each reachable vertex except the source.
        /// Unreachable vertices have infinite distance. For a sparse distance map use `shortestDistances(from:using:)`.
        @inlinable
        public func shortestPaths(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
            var distances = Dictionary(uniqueKeysWithValues: graph.vertices().lazy.map { ($0, Cost<Weight>.infinite) })
            var predecessors: [Graph.VertexDescriptor: Graph.EdgeDescriptor?] = [source: nil]
            var reached = SparsePropertyMap<Graph.VertexDescriptor, Weight>()
            search(from: source, in: graph, storingIn: &reached, observation: observation) { vertex, edge in
                predecessors[vertex] = edge
            }
            for (vertex, distance) in reached.values {
                distances[vertex] = .finite(distance)
            }
            return SingleSourceShortestPaths(source: source, distances: distances, predecessors: predecessors, hasNegativeCycle: false)
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Computes distances for nonnegative edge weights using Dijkstra's algorithm.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph, EdgeWeight: NonnegativeWeight>(weight: CostDefinition<Graph, EdgeWeight>) -> Self
        where Self == DijkstraShortestPathAlgorithm<Graph, EdgeWeight> {
            .init(weight: weight)
        }
    }

    extension DijkstraShortestPathAlgorithm: ShortestDistancesAlgorithm {
        public typealias Distance = Weight

        /// Uses the supplied map for tentative and final distances. Initially every vertex must map to nil.
        @inlinable
        public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Weight?>>(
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
        public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Weight?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?
        ) {
            search(from: source, in: graph, storingIn: &distances, observation: observation) { _, _ in }
        }

        // Eager searches only need the latest labels. The lazy iterator keeps snapshots for each visit.
        @inlinable
        func search<Map: MutablePropertyMap<Graph.VertexDescriptor, Weight?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?,
            onRelaxation: (Graph.VertexDescriptor, Graph.EdgeDescriptor) -> Void
        ) {
            var frontier = PriorityQueue<DistanceEntry>()
            distances[source] = .zero
            frontier.enqueue(.init(vertex: source, distance: .zero))

            while let entry = frontier.dequeue() {
                // A cheaper route can reach the same vertex while this entry is queued.
                guard distances[entry.vertex] == entry.distance else { continue }
                observation?.receive(.vertexExamined(entry.vertex))
                for edge in graph.outgoingEdges(of: entry.vertex) {
                    observation?.receive(.edgeExamined(edge))
                    guard let next = graph.destination(of: edge) else { continue }
                    guard let candidate = configuration.candidate(from: entry.vertex, at: .finite(entry.distance), via: edge, to: next, in: graph),
                        distances[next].map({ candidate < $0 }) ?? true
                    else {
                        observation?.receive(.edgeNotRelaxed(edge))
                        continue
                    }
                    distances[next] = candidate
                    onRelaxation(next, edge)
                    frontier.enqueue(.init(vertex: next, distance: candidate))
                    observation?.receive(.edgeRelaxed(.init(edge: edge, newCost: candidate)))
                }
                observation?.receive(.vertexFinished(entry.vertex))
            }
        }

        @usableFromInline
        struct DistanceEntry: Comparable {
            @usableFromInline let vertex: Graph.VertexDescriptor
            @usableFromInline let distance: Weight

            @inlinable init(vertex: Graph.VertexDescriptor, distance: Weight) {
                self.vertex = vertex
                self.distance = distance
            }

            @inlinable static func < (lhs: Self, rhs: Self) -> Bool { lhs.distance < rhs.distance }
            @inlinable static func == (lhs: Self, rhs: Self) -> Bool { lhs.distance == rhs.distance }
        }
    }

    extension DijkstraShortestPathAlgorithm.Event: VertexExaminedEvent, EdgeExaminedEvent, EdgeRelaxedEvent {
        /// Returns an examined vertex carried by the event.
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        /// Returns an examined edge carried by the event.
        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }

        /// Returns a successful edge relaxation carried by the event.
        @inlinable
        public static func relaxation(from event: Self) -> EdgeRelaxation<Graph.EdgeDescriptor, EdgeWeight.Distance>? {
            guard case .edgeRelaxed(let relaxation) = event else { return nil }
            return relaxation
        }
    }
#endif
