/// A search that puts all its starting vertices in one frontier at distance zero.
public protocol MultiSourceSearchAlgorithm<Graph, Distance>: SearchAlgorithm, ShortestDistancesAlgorithm
where SearchSequence: SettledSearch, SearchSequence.SearchedGraph == Graph, SearchSequence.Event == Event {
    /// Seeds a single lazy search with the given roots.
    func search(
        fromAnyOf sources: [Graph.VertexDescriptor],
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MultiSourceVisits<SearchSequence, Distance>
}

extension IncidenceGraph {
    /// Visits each reachable vertex once, with its winning origin and distance.
    /// The finite input sequence is saved once. Each iteration starts a fresh search.
    public func search<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        using algorithm: A
    )
        -> MultiSourceVisits<A.SearchSequence, A.Distance> where A.Graph == Self
    {
        algorithm.search(fromAnyOf: Array(sources), in: self, observation: nil)
    }

    /// Records distances from the nearest source, omitting vertices outside the search budget.
    public func shortestDistances<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        using algorithm: A
    )
        -> [VertexDescriptor: A.Distance] where A.Graph == Self, VertexDescriptor: Hashable
    {
        shortestDistances(fromAnyOf: sources, storingIn: SparsePropertyMap<VertexDescriptor, A.Distance>(), using: algorithm).values
    }

    /// Writes each settled distance into the caller's initially empty map.
    public func shortestDistances<A: MultiSourceSearchAlgorithm, M: MutablePropertyMap<VertexDescriptor, A.Distance?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn map: inout M,
        using algorithm: A
    ) where A.Graph == Self {
        for visit in search(fromAnyOf: sources, using: algorithm) {
            map[visit.currentVertex] = visit.settledDistance
        }
    }

    /// Returns the supplied map populated with costs from the nearest root.
    public func shortestDistances<A: MultiSourceSearchAlgorithm, M: MutablePropertyMap<VertexDescriptor, A.Distance?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn emptyMap: M,
        using algorithm: A
    ) -> M where A.Graph == Self {
        var result = emptyMap
        shortestDistances(fromAnyOf: sources, storingIn: &result, using: algorithm)
        return result
    }

    /// Stops as soon as the destination settles.
    public func shortestDistance<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        to destination: VertexDescriptor,
        using algorithm: A
    ) -> A.Distance? where A.Graph == Self {
        search(fromAnyOf: sources, using: algorithm).first { $0.currentVertex == destination }?.settledDistance
    }

    /// Reconstructs one shortest path from a nearest source.
    public func shortestPath<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        to destination: VertexDescriptor,
        using algorithm: A
    ) -> Path<VertexDescriptor, EdgeDescriptor>? where A.Graph == Self {
        search(fromAnyOf: sources, using: algorithm).settledPaths().path(to: destination)
    }
}

extension ObservedAlgorithm: MultiSourceSearchAlgorithm where Base: MultiSourceSearchAlgorithm {
    /// Carries the observer into each independent iteration.
    public func search(
        fromAnyOf sources: [Base.Graph.VertexDescriptor],
        in graph: Base.Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MultiSourceVisits<Base.SearchSequence, Base.Distance> {
        withObservation(observation) { base, combined in base.search(fromAnyOf: sources, in: graph, observation: combined) }
    }
}

/// A nearest-source search. Equal-cost routes retain the first label assigned at that cost.
public struct MultiSourceVisits<Base: SettledSearch, Distance>: SettledSearch {
    public typealias Event = Base.Event
    public typealias Graph = Base.SearchedGraph
    public typealias Vertex = Base.Element.Vertex
    public typealias Edge = Base.Element.Edge
    /// The graph used for reconstruction.
    public let searchedGraph: Graph
    let start: (AlgorithmObservation<Event>?) -> Base.Iterator?
    let distance: (Base.Element) -> Distance

    /// Adapts a strategy's seeded iterators to the distance type of its map queries.
    /// Each call to `start` must produce a fresh iterator, or nil for an empty search.
    public init(
        searchedGraph: Graph,
        start: @escaping (AlgorithmObservation<Event>?) -> Base.Iterator?,
        distance: @escaping (Base.Element) -> Distance
    ) {
        self.searchedGraph = searchedGraph
        self.start = start
        self.distance = distance
    }

    /// A final label and its originating source.
    public struct Visit: SettledVisit {
        public let origin: Vertex
        public let currentVertex: Vertex
        public let settledDistance: Distance
        public let settledPredecessor: Edge?
    }

    /// Adapts the original iterator to nearest-source labels.
    public struct Iterator: IteratorProtocol {
        let visits: MultiSourceVisits
        var base: Base.Iterator?

        public mutating func next() -> Visit? {
            guard let visit = base?.next() else { return nil }
            let vertex = visit.currentVertex
            let edge = visit.settledPredecessor
            return Visit(origin: visit.origin, currentVertex: vertex, settledDistance: visits.distance(visit), settledPredecessor: edge)
        }
    }

    public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator {
        Iterator(visits: self, base: start(observation))
    }

    public func makeIterator() -> Iterator { makeIterator(observation: nil) }
}

extension BFSSearch: MultiSourceSearchAlgorithm {
    /// Enqueues distinct roots in input order. Each root consumes one discovery.
    public func search(
        fromAnyOf sources: [Graph.VertexDescriptor],
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MultiSourceVisits<SearchSequence, Int> {
        MultiSourceVisits(
            searchedGraph: graph,
            start: { later in
                guard let first = sources.first, discoveryLimit != 0, expansions.remaining != 0 else { return nil }
                var iterator = search(from: first, in: graph, observation: observation).makeIterator(observation: later)
                iterator.origins = [first: first]
                for root in sources.dropFirst() {
                    if iterator.discoveries.vertices.count == discoveryLimit { break }
                    guard iterator.discoveries.vertices[root] == nil else { continue }
                    iterator.discoveries.vertices[root] = .init(depth: 0, predecessor: nil)
                    iterator.origins?[root] = root
                    iterator.queue.enqueue(root)
                    iterator.observation?.receive(.vertexDiscovered(root))
                }
                return iterator
            },
            distance: { Int($0.depth()) }
        )
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension DijkstraSearch: MultiSourceSearchAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Seeds one priority queue with each distinct starting vertex at zero cost.
        public func search(
            fromAnyOf sources: [Graph.VertexDescriptor],
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MultiSourceVisits<SearchSequence, Weight> {
            MultiSourceVisits(
                searchedGraph: graph,
                start: { later in
                    guard let first = sources.first, configuration.expansions.remaining != 0 else { return nil }
                    var iterator = search(from: first, in: graph, observation: observation).makeIterator(observation: later)
                    iterator.state.origins = [first: first]
                    for root in sources.dropFirst() where iterator.state.labels.distance(to: root) == .infinite {
                        iterator.state.origins?[root] = root
                        iterator.state.labels.record(.zero, at: root)
                        iterator.state.queue.enqueue(.init(vertex: root, cost: .finite(.zero)))
                    }
                    return iterator
                },
                distance: { $0.currentDistance() }
            )
        }
    }
#endif
