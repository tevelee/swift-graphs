#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension DialShortestDistances where Graph.VertexDescriptor: Hashable {
        /// Completes the minimum-cost level so that later zero-cost arrivals are included.
        public func recordingAllPredecessors() -> AllPredecessors<Graph, Event> {
            AllPredecessors { graph, source, condition, observation, predecessors in
                var frontier = BoundedFrontier<Graph.VertexDescriptor>(maximum: maximumEdgeWeight, useDeque: useDeque)
                var costs = SparsePropertyMap<Graph.VertexDescriptor, Int>()
                costs[source] = 0
                frontier.insert(source, at: 0)
                var best: Int?
                var goals: [Graph.VertexDescriptor] = []
                while !graph.hasRunOut,
                    let (vertex, distance) = frontier.advance(
                        in: graph,
                        distances: &costs,
                        weight: { weight.costToExplore($0, graph) },
                        observation: observation,
                        until: best,
                        tied: { predecessors.record(from: $0, to: $1, via: $2) },
                        predecessor: { predecessors.record(from: $0, to: $1, via: $2, replacing: true) }
                    )
                {
                    if condition(vertex) {
                        best = distance
                        goals.append(vertex)
                    }
                }
                return goals
            }
        }
    }

    extension AllShortestPathsAlgorithm {
        /// Configures Dial before selecting `recordingAllPredecessors()`.
        public static func dial<G: IncidenceGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> DialShortestDistances<G>
        where Self == AllPredecessors<G, DialShortestDistances<G>.Event>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }
        /// Configures a binary deque before selecting `recordingAllPredecessors()`.
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> DialShortestDistances<G>
        where Self == AllPredecessors<G, DialShortestDistances<G>.Event>, G.VertexDescriptor: Hashable { .init(binaryWeight: weight) }
    }

    extension AllShortestPathsUntilAlgorithm {
        /// Configures Dial before selecting `recordingAllPredecessors()`.
        public static func dial<G: IncidenceGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> DialShortestDistances<G>
        where Self == AllPredecessors<G, DialShortestDistances<G>.Event>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }
        /// Configures a binary deque before selecting `recordingAllPredecessors()`.
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> DialShortestDistances<G>
        where Self == AllPredecessors<G, DialShortestDistances<G>.Event>, G.VertexDescriptor: Hashable { .init(binaryWeight: weight) }
    }
#endif
