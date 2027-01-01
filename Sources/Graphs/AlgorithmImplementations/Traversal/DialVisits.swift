#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// The visits of a ``Dial`` search, nearest first. The search advances as you read them, and each distance is final.
    public struct DialVisits<G: IncidenceGraph>: SettledSearch, LazySequenceProtocol where G.VertexDescriptor: Hashable {
        public typealias Event = Dial<G>.Event
        /// The graph used for path reconstruction.
        public let searchedGraph: G
        @usableFromInline let source: G.VertexDescriptor
        @usableFromInline let strategy: Dial<G>

        @inlinable
        init(searchedGraph: G, source: G.VertexDescriptor, strategy: Dial<G>) {
            self.searchedGraph = searchedGraph
            self.source = source
            self.strategy = strategy
        }

        /// A final distance and the edge that established it.
        public struct Visit: SettledVisit {
            public let origin: G.VertexDescriptor
            public let currentVertex: G.VertexDescriptor
            public let settledDistance: Int
            public let settledPredecessor: G.EdgeDescriptor?

            @inlinable
            init(origin: G.VertexDescriptor, currentVertex: G.VertexDescriptor, settledDistance: Int, settledPredecessor: G.EdgeDescriptor?) {
                self.origin = origin
                self.currentVertex = currentVertex
                self.settledDistance = settledDistance
                self.settledPredecessor = settledPredecessor
            }
        }

        /// The buckets, tentative costs and predecessor edges for one run.
        public struct Iterator: IteratorProtocol {
            @usableFromInline var finished = false
            @usableFromInline let search: DialVisits
            @usableFromInline let observation: AlgorithmObservation<Event>?
            @usableFromInline var frontier: BoundedFrontier<G.VertexDescriptor>
            @usableFromInline var costs = SparsePropertyMap<G.VertexDescriptor, Int>()
            @usableFromInline var origins: [G.VertexDescriptor: G.VertexDescriptor]?
            @usableFromInline var predecessors: [G.VertexDescriptor: G.EdgeDescriptor] = [:]

            @inlinable
            init(_ search: DialVisits, observation: AlgorithmObservation<Event>?) {
                self.search = search
                self.observation = observation
                frontier = BoundedFrontier(
                    maximum: search.strategy.maximumEdgeWeight,
                    useDeque: search.strategy.useDeque,
                    cancellation: GraphCancellation(G.self)
                )
                enqueueRoot(search.source)
            }

            @inlinable
            mutating func enqueueRoot(_ root: G.VertexDescriptor) {
                costs[root] = 0
                frontier.insert(root, at: 0)
            }

            @inlinable
            mutating func seedAdditionalRoots(_ roots: ArraySlice<G.VertexDescriptor>) {
                origins = [search.source: search.source]
                for root in roots {
                    if search.searchedGraph.hasRunOut { break }
                    guard costs[root] == nil else { continue }
                    origins?[root] = root
                    enqueueRoot(root)
                }
            }

            @inlinable
            public mutating func next() -> Visit? {
                guard !finished else { return nil }
                let visit = advance(expandingGoal: true, matching: { _ in true })
                if visit == nil { finished = true }
                return visit
            }

            // Observers see a complete visit before the goal predicate runs.
            @inlinable
            mutating func firstGoal(_ matches: (G.VertexDescriptor) -> Bool) -> Visit? {
                advance(expandingGoal: observation != nil, matching: matches)
            }

            @inlinable
            func path(to goal: Visit) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
                GraphPath(from: goal.origin, to: goal.currentVertex, in: search.searchedGraph, limit: predecessors.count + 1) {
                    predecessors[$0]
                }
            }

            @inlinable
            mutating func advance(expandingGoal: Bool, matching matches: (G.VertexDescriptor) -> Bool) -> Visit? {
                let graph = search.searchedGraph
                let weight = search.strategy.weight
                let cancellation = frontier.cancellation
                guard
                    let entry = frontier.advance(
                        in: graph,
                        rows: search.strategy.rows,
                        distances: &costs,
                        weight: { weight.costToExplore($0, graph) },
                        observation: observation,
                        expandingGoal: expandingGoal,
                        matching: matches,
                        predecessor: { from, next, edge in
                            predecessors[next] = edge
                            guard origins != nil, !cancellation.hasRunOut, let origin = origins?[from], !cancellation.hasRunOut else { return }
                            origins?[next] = origin
                        }
                    )
                else { return nil }
                let origin = origins?[entry.vertex] ?? search.source
                return cancellation.checkedRead(
                    Visit(
                        origin: origin,
                        currentVertex: entry.vertex,
                        settledDistance: entry.distance,
                        settledPredecessor: predecessors[entry.vertex]
                    )
                )
            }
        }

        @inlinable
        public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator { Iterator(self, observation: observation) }
        @inlinable
        public func makeIterator() -> Iterator { makeIterator(observation: nil) }
    }

    extension DialVisits.Visit: Sendable where G.VertexDescriptor: Sendable, G.EdgeDescriptor: Sendable {}

    extension Dial: SearchAlgorithm, ShortestPathAlgorithm, ShortestPathUntilAlgorithm, ShortestDistanceAlgorithm
    where Graph.VertexDescriptor: Hashable {
        /// Starts a lazy search using the configured frontier.
        @inlinable
        public func search(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> ObservedAlgorithm<DialVisits<Graph>> {
            .init(base: DialVisits(searchedGraph: graph, source: source, strategy: self), observation: observation)
        }

        /// Stops as soon as a matching vertex settles.
        @inlinable
        public func shortestDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Int? {
            var iterator = search(from: source, in: graph, observation: observation).makeIterator()
            return iterator.firstGoal(isGoal)?.settledDistance
        }

        /// Reconstructs a path to the nearest matching vertex.
        @inlinable
        public func shortestPath(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            var iterator = search(from: source, in: graph, observation: observation).makeIterator()
            guard let visit = iterator.firstGoal(condition) else { return nil }
            return iterator.path(to: visit)
        }
    }

    extension Dial: MultiSourceSearchAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Starts every distinct root at cost zero in the same buckets or deque.
        @inlinable
        public func search(
            fromAnyOf sources: [Graph.VertexDescriptor],
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MultiSourceVisits<ObservedAlgorithm<DialVisits<Graph>>, Int> {
            seededVisits(
                from: sources,
                in: graph,
                observation: observation,
                finish: { iterator, isGoal, includingPath in
                    guard let goal = iterator.firstGoal(isGoal) else { return nil }
                    return (goal.settledDistance, includingPath ? iterator.path(to: goal) : nil)
                },
                seed: { $0.seedAdditionalRoots($1) }
            )
        }
    }

    extension Dial: SingleSourceShortestPathAlgorithm where Graph: VertexListGraph, Graph.VertexDescriptor: Hashable {
        /// Computes a complete tree, retaining infinite labels for unreachable listed vertices.
        @inlinable
        public func shortestPaths(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Int> {
            search(from: source, in: graph, observation: observation).savedPaths(from: source, listing: rows?.vertices, distance: { $0 })
        }
    }
#endif
