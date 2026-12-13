#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Lazy visits in nondecreasing integer distance order.
    public struct DialSearch<G: IncidenceGraph>: SettledSearch where G.VertexDescriptor: Hashable {
        public typealias Event = DialShortestDistances<G>.Event
        /// The graph used for path reconstruction.
        public let searchedGraph: G
        let source: G.VertexDescriptor
        let strategy: DialShortestDistances<G>

        /// A final distance and the edge that established it.
        public struct Visit: SettledVisit {
            public let origin: G.VertexDescriptor
            public let currentVertex: G.VertexDescriptor
            public let settledDistance: Int
            public let settledPredecessor: G.EdgeDescriptor?
        }

        /// The buckets, tentative costs and predecessor edges for one run.
        public struct Iterator: IteratorProtocol {
            let search: DialSearch
            let observation: AlgorithmObservation<Event>?
            var frontier: BoundedFrontier<G.VertexDescriptor>
            var costs = SparsePropertyMap<G.VertexDescriptor, Int>()
            var predecessors: [G.VertexDescriptor: G.EdgeDescriptor] = [:]

            init(_ search: DialSearch, observation: AlgorithmObservation<Event>?) {
                self.search = search
                self.observation = observation
                frontier = BoundedFrontier(maximum: search.strategy.maximumEdgeWeight, useDeque: search.strategy.useDeque)
                costs[search.source] = 0
                frontier.insert(search.source, at: 0)
            }

            public mutating func next() -> Visit? {
                let graph = search.searchedGraph
                let weight = search.strategy.weight
                guard
                    let entry = frontier.advance(
                        in: graph,
                        distances: &costs,
                        weight: { weight.costToExplore($0, graph) },
                        observation: observation,
                        predecessor: { predecessors[$0] = $1 }
                    )
                else { return nil }
                return Visit(
                    origin: search.source,
                    currentVertex: entry.vertex,
                    settledDistance: entry.distance,
                    settledPredecessor: predecessors[entry.vertex]
                )
            }
        }

        public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator { Iterator(self, observation: observation) }
        public func makeIterator() -> Iterator { makeIterator(observation: nil) }
    }

    extension DialShortestDistances: SearchAlgorithm, ShortestPathAlgorithm, ShortestPathUntilAlgorithm, ShortestDistanceAlgorithm
    where Graph.VertexDescriptor: Hashable {
        /// Starts a lazy search using the configured frontier.
        public func search(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> ObservedAlgorithm<DialSearch<Graph>> {
            DialSearch(searchedGraph: graph, source: source, strategy: self).observing { observation?.receive($0) }
        }

        /// Stops as soon as a matching vertex settles.
        public func shortestDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Int? {
            search(from: source, in: graph, observation: observation).first { isGoal($0.currentVertex) }?.settledDistance
        }

        /// Reconstructs a path to the nearest matching vertex.
        public func shortestPath(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            var iterator = search(from: source, in: graph, observation: observation).makeIterator()
            while let visit = iterator.next() {
                if condition(visit.currentVertex) {
                    return Path(from: source, to: visit.currentVertex, in: graph, limit: iterator.predecessors.count + 1) { iterator.predecessors[$0] }
                }
            }
            return nil
        }
    }

    extension DialShortestDistances: SingleSourceShortestPathAlgorithm where Graph: VertexListGraph, Graph.VertexDescriptor: Hashable {
        /// Computes a complete tree, retaining infinite labels for unreachable listed vertices.
        public func shortestPaths(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Int> {
            var distances = Dictionary(uniqueKeysWithValues: graph.vertices().map { ($0, Cost<Int>.infinite) })
            var predecessors: [Graph.VertexDescriptor: Graph.EdgeDescriptor?] = [:]
            for visit in search(from: source, in: graph, observation: observation) {
                distances[visit.currentVertex] = .finite(visit.settledDistance)
                predecessors[visit.currentVertex] = visit.settledPredecessor
            }
            return .init(source: source, distances: distances, predecessors: predecessors, hasNegativeCycle: false)
        }
    }
#endif
