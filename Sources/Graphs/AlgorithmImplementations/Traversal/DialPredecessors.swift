#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension DialShortestDistances where Graph.VertexDescriptor: Hashable {
        /// Completes the minimum-cost level so that later zero-cost arrivals are included.
        @inlinable
        public func recordingAllPredecessors() -> AllPredecessors<Graph, Event> {
            AllPredecessors { graph, rows, source, condition, observation in
                var frontier = BoundedFrontier<Graph.VertexDescriptor>(
                    maximum: maximumEdgeWeight,
                    useDeque: useDeque,
                    cancellation: GraphCancellation(Graph.self)
                )
                var labels = OptimalPredecessors<Graph, Int>(source: source)
                frontier.insert(source, at: 0)
                var best: Int?
                while !graph.hasRunOut,
                    let (vertex, distance) = frontier.advance(
                        in: graph,
                        rows: rows,
                        distances: &labels.costs,
                        weight: { weight.costToExplore($0, graph) },
                        observation: observation,
                        until: best,
                        tied: { _, next, edge in labels.predecessors[next, default: []].append(edge) },
                        predecessor: { _, next, edge in labels.predecessors[next] = [edge] }
                    )
                {
                    if condition?(vertex) == true {
                        best = distance
                        labels.goals.append(vertex)
                    }
                }
                return labels
            }
        }
    }

    extension AllShortestPathsAlgorithm {
        /// Configures Dial before selecting `recordingAllPredecessors()`.
        @inlinable
        public static func dial<G: IncidenceGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> DialShortestDistances<G>
        where Self == AllPredecessors<G, DialShortestDistances<G>.Event>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> DialShortestDistances<G>
        where Self == AllPredecessors<G, DialShortestDistances<G>.Event>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .value)
        }
        /// Configures a binary deque before selecting `recordingAllPredecessors()`.
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> DialShortestDistances<G>
        where Self == AllPredecessors<G, DialShortestDistances<G>.Event>, G.VertexDescriptor: Hashable { .init(binaryWeight: weight) }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> DialShortestDistances<G>
        where Self == AllPredecessors<G, DialShortestDistances<G>.Event>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(binaryWeight: .value)
        }
    }

#endif
