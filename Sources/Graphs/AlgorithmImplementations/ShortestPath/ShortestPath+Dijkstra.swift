#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestDistanceAlgorithm {
        /// Returns the cost of reaching the nearest goal. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph, EdgeWeight: NonnegativeWeight>(weight: CostDefinition<Graph, EdgeWeight>) -> Self
        where Self == Dijkstra<Graph, EdgeWeight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    extension ShortestDistanceAlgorithm where Self: ShortestDistancesAlgorithm & SearchAlgorithm {
        /// Uses stored weights such as `UInt`. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == Dijkstra<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: NonnegativeWeight {
            .init(weight: .value)
        }
    }

    extension ShortestPathAlgorithm where Self: ShortestDistanceAlgorithm {
        /// Finds a least-cost path. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == Dijkstra<Graph, EdgeWeight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    extension ShortestPathAlgorithm where Self: ShortestDistancesAlgorithm & SearchAlgorithm & ShortestDistanceAlgorithm {
        /// Uses stored weights such as `UInt`. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == Dijkstra<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: NonnegativeWeight {
            .init(weight: .value)
        }
    }

    extension Dijkstra: ShortestPathAlgorithm, ShortestPathUntilAlgorithm where Graph.VertexDescriptor: Hashable {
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
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            guard let result = firstGoal(from: source, until: condition, in: graph, observation: observation) else { return nil }
            return result.recordedPath(to: result.currentVertex, in: graph)
        }

        @inlinable
        func firstGoal(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> DijkstraVisits<Graph, EdgeWeight>.Visit? {
            configuration.firstGoal(from: source, until: isGoal, in: graph, skippingSettledDestinations: false, observation: observation)
        }
    }

    extension Dijkstra: ShortestDistanceAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Returns the travel cost at the first goal reached by the search.
        @inlinable
        public func shortestDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Weight? {
            guard let goal = firstGoal(from: source, until: isGoal, in: graph, observation: observation) else { return nil }
            return configuration.cancellation.checkedRead(goal.currentDistance())
        }
    }

    extension Dijkstra: AlgorithmObserving {}

    extension ShortestPathsForAllPairsAlgorithm {
        /// Use `shortestPaths(repeating: .dijkstra(weight: .unit))`. With `using:`, append `.allPairs()`.
        /// For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @inlinable
        public static func dijkstra<G: IncidenceGraph & VertexListGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>
        ) -> Dijkstra<G, W>
        where Self == RepeatedSingleSource<Dijkstra<G, W>>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Use `shortestPaths(repeating: .dijkstra())`. With `using:`, append `.allPairs()`.
        /// To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Dijkstra<G, G.Payload>
        where
            Self == RepeatedSingleSource<Dijkstra<G, G.Payload>>,
            G.VertexDescriptor: Hashable,
            G.Payload: NonnegativeWeight
        {
            .init(weight: .value)
        }
    }

    extension SingleSourceShortestPathAlgorithm {
        /// Saves distances and predecessor edges for repeated queries. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph: IncidenceGraph & VertexListGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == Dijkstra<Graph, EdgeWeight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses stored weights such as `UInt`. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == Dijkstra<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: NonnegativeWeight {
            .init(weight: .value)
        }
    }

    extension Dijkstra: SingleSourceShortestPathAlgorithm where Graph: VertexListGraph, Graph.VertexDescriptor: Hashable {
        /// Saves a distance for every listed vertex and the incoming edge of each reachable vertex except the source.
        /// Unreachable vertices have infinite distance. For a sparse distance map use `shortestDistances(from:using:)`.
        @inlinable
        public func shortestPaths(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
            var (distances, order) = graph.initialPathDistances(sharing: rows?.vertices, as: Weight.self)
            var predecessors: [Graph.VertexDescriptor: Graph.EdgeDescriptor?] = [:]
            var reached = SparsePropertyMap<Graph.VertexDescriptor, Weight>()
            // Only a live heap entry can finalize a cost. Avoid rehashing the entire
            // settled prefix after the last observation or an interruption.
            let complete = search(
                from: source,
                in: graph,
                storingIn: &reached,
                observation: observation,
                onSettlement: { vertex, distance in
                    // The source settles before the first relaxation, unless the budget is zero.
                    if predecessors.isEmpty { predecessors[vertex] = .some(nil) }
                    distances[vertex] = .finite(distance)
                },
                onDiscard: { predecessors[$0] = nil },
                onRelaxation: { vertex, edge in predecessors[vertex] = edge }
            )
            return SingleSourceShortestPaths(
                source: source,
                distances: distances,
                predecessors: predecessors,
                hasNegativeCycle: false,
                isComplete: complete
            ).savingListing(order)
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Computes the cost of reaching each vertex. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph, EdgeWeight: NonnegativeWeight>(weight: CostDefinition<Graph, EdgeWeight>) -> Self
        where Self == Dijkstra<Graph, EdgeWeight> {
            .init(weight: weight)
        }

        /// Uses stored weights such as `UInt`. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == Dijkstra<Graph, Graph.Payload>, Graph.Payload: NonnegativeWeight {
            .init(weight: .value)
        }
    }

    extension Dijkstra: ShortestDistancesAlgorithm {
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
        @discardableResult
        public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Weight?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            search(from: source, in: graph, storingIn: &distances, observation: observation) { _, _ in }
        }

        // Eager searches only need the latest labels. The lazy iterator keeps snapshots for each visit.
        @inlinable
        func search<Map: MutablePropertyMap<Graph.VertexDescriptor, Weight?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?,
            onSettlement: (Graph.VertexDescriptor, Weight) -> Void = { _, _ in },
            onDiscard: (Graph.VertexDescriptor) -> Void = { _ in },
            onRelaxation: (Graph.VertexDescriptor, Graph.EdgeDescriptor) -> Void
        ) -> Bool {
            let cancellation = GraphCancellation(Graph.self)
            var budget = configuration.expansions
            guard budget.remaining != 0, !cancellation.hasRunOut else { return false }
            // Select the row source once, outside the priority queue loop.
            func run<Row: Sequence<Graph.EdgeDescriptor>>(_ edges: (Graph.VertexDescriptor) -> Row) -> Bool {
                var frontier = HeapFrontier<Graph.VertexDescriptor, Weight>()
                distances[source] = .zero
                frontier.insert(source, at: .zero)
                // Each strict improvement leaves one superseded entry in the heap.
                // When there are none, the popped distance needs no map lookup.
                var staleEntries = 0
                while budget.remaining != 0, !cancellation.hasRunOut, let entry = frontier.pop() {
                    if staleEntries > 0 {
                        // Count the entry just removed as well as those still queued.
                        if frontier.count < staleEntries { return !cancellation.hasRunOut }
                        if distances[entry.vertex] != entry.distance {
                            staleEntries -= 1
                            continue
                        }
                    }
                    if cancellation.hasRunOut {
                        // A map read can cancel after pop. The entry is still tentative,
                        // but finish can only clear entries that remain in the heap.
                        distances[entry.vertex] = nil
                        onDiscard(entry.vertex)
                        break
                    }
                    _ = budget.take()
                    onSettlement(entry.vertex, entry.distance)
                    guard !cancellation.hasRunOut else { break }
                    observation?.receive(.vertexExamined(entry.vertex))
                    frontier.relax(
                        along: edges(entry.vertex),
                        in: graph,
                        distances: &distances,
                        cancellation: cancellation,
                        examining: { observation?.receive(.edgeExamined($0)) },
                        candidate: { edge, next in
                            configuration.candidate(from: entry.vertex, at: .finite(entry.distance), via: edge, to: next, in: graph)
                        },
                        replacing: { staleEntries += 1 },
                        improved: { edge, next, cost in
                            onRelaxation(next, edge)
                            guard !cancellation.hasRunOut else { return }
                            observation?.receive(.edgeRelaxed(.init(edge: edge, newCost: cost)))
                        },
                        unchanged: { edge, _, _ in observation?.receive(.edgeNotRelaxed(edge)) }
                    )
                    if cancellation.hasRunOut { break }
                    observation?.receive(.vertexFinished(entry.vertex))
                }

                if frontier.count == staleEntries { return !cancellation.hasRunOut }
                frontier.discardPending(in: &distances, staleEntries: staleEntries, onDiscard: onDiscard)
                return false
            }

            if let rows, SearchRows<Graph>.needsReplay {
                return run { rows.edges(of: $0, in: graph, cancellation: cancellation) }
            }
            return run { graph.outgoingEdges(of: $0) }
        }

    }

    extension Dijkstra.Event: VertexExaminedEvent, VertexFinishedEvent, EdgeExaminedEvent, EdgeRelaxedEvent, EdgeNotRelaxedEvent {
        /// Returns a finished vertex carried by the event.
        @inlinable
        public static func finishedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexFinished(let vertex) = event else { return nil }
            return vertex
        }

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

        /// Returns the edge that did not improve the distance.
        @inlinable
        public static func unrelaxedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeNotRelaxed(let edge) = event else { return nil }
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
