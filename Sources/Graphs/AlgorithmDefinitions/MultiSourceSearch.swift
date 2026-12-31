/// A search that puts all its starting vertices in one frontier at distance zero.
public protocol MultiSourceSearchAlgorithm<Graph, Distance>: AlgorithmObserving {
    /// The graph shared by the starting vertices.
    associatedtype Graph: IncidenceGraph
    /// The cost of reaching a vertex from its nearest source.
    associatedtype Distance
    /// The settling search that supplies the visits and their origins.
    associatedtype SearchSequence: SettledSearch where SearchSequence.SearchedGraph == Graph, SearchSequence.Event == Event

    /// Seeds a single lazy search with the given roots.
    /// Strategies that can stop early must supply a completion check when creating the visits.
    func search(
        fromAnyOf sources: [Graph.VertexDescriptor],
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MultiSourceVisits<SearchSequence, Distance>
}

/// Operations starting at any of the supplied vertices.
///
/// Creating a query stores the graph and the source sequence without reading either.
/// Each operation consumes the sources independently. Use a collection for repeated
/// queries. For a single-pass source sequence, run one operation or save the sources
/// in an array first. To share one search across destinations, call
/// `search(using:).settledPaths()`.
public struct MultiSourceQueries<Base: IncidenceGraph, Sources: Sequence> where Sources.Element == Base.VertexDescriptor {
    @usableFromInline let graph: Base
    @usableFromInline let sources: Sources

    @inlinable
    init(graph: Base, sources: Sources) {
        self.graph = graph
        self.sources = sources
    }
}

extension MultiSourceQueries: Sendable where Base: Sendable, Sources: Sendable {}

extension IncidenceGraph {
    /// Selects the starting vertices for a search, a reachability query or a forest.
    ///
    /// For example, `roads.fromAnyOf(stations).shortestPath(to: airport)` finds
    /// a route with the fewest edges and identifies the winning station.
    /// - Complexity: O(1). The source sequence is read when a query runs.
    @inlinable
    public func fromAnyOf<Sources: Sequence>(_ sources: Sources) -> MultiSourceQueries<Self, Sources>
    where Sources.Element == VertexDescriptor {
        MultiSourceQueries(graph: self, sources: sources)
    }
}

extension MultiSourceQueries {
    /// Visits each reachable vertex once, with its winning origin and distance.
    /// The finite input sequence is saved once. Each iteration starts a fresh search.
    /// With task cancellation enabled, an interruption while collecting roots
    /// or preparing the sequence leaves it empty. Once the roots are saved,
    /// cancellation during seeding ends only that iterator. A fresh iterator
    /// retries with all the saved roots.
    @inlinable
    public func search<A: MultiSourceSearchAlgorithm>(
        using algorithm: A
    )
        -> MultiSourceVisits<A.SearchSequence, A.Distance> where A.Graph == Base
    {
        let cancellation = GraphCancellation(Base.self)
        let roots = cancellation.collected(sources)
        guard !cancellation.hasRunOut else { return .init(interruptedIn: graph) }
        let visits = algorithm.search(fromAnyOf: roots, in: graph, observation: nil)
        return cancellation.hasRunOut ? .init(interruptedIn: graph) : visits
    }

    /// Records distances from the nearest source, omitting vertices outside the search budget.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistances<A: MultiSourceSearchAlgorithm>(
        using algorithm: A
    )
        -> [Base.VertexDescriptor: A.Distance] where A.Graph == Base, Base.VertexDescriptor: Hashable
    {
        shortestDistances(storingIn: SparsePropertyMap<Base.VertexDescriptor, A.Distance>(), using: algorithm).values
    }

    /// Writes each settled distance into the caller's initially empty map.
    ///
    /// Returns true if the search finished under its traversal rules, including when
    /// there are no sources. If cancellation or a work limit interrupts the search,
    /// settled distances remain valid, but a missing vertex might still be reachable.
    @discardableResult
    @inlinable
    public func shortestDistances<A: MultiSourceSearchAlgorithm, M: MutablePropertyMap<Base.VertexDescriptor, A.Distance?>>(
        storingIn map: inout M,
        using algorithm: A
    ) -> Bool where A.Graph == Base {
        var iterator = search(using: algorithm).makeIterator()
        // Inspect the terminal frontier before next() releases it.
        while let visit = iterator.advance() {
            map[visit.currentVertex] = visit.settledDistance
        }
        guard !graph.hasRunOut, let setup = iterator.visits.setup else { return false }
        return setup.isComplete(iterator.base) && !graph.hasRunOut
    }

    /// Returns the supplied map populated with costs from the nearest root.
    @inlinable
    public func shortestDistances<A: MultiSourceSearchAlgorithm, M: MutablePropertyMap<Base.VertexDescriptor, A.Distance?>>(
        storingIn emptyMap: M,
        using algorithm: A
    ) -> M where A.Graph == Base {
        var result = emptyMap
        shortestDistances(storingIn: &result, using: algorithm)
        return result
    }

    /// Returns the minimum cost from any source. Unobserved built-in searches
    /// stop at settlement without requesting the destination's outgoing edges.
    /// Observers still receive a complete visit for the destination.
    @inlinable
    public func shortestDistance<A: MultiSourceSearchAlgorithm>(
        to destination: Base.VertexDescriptor,
        using algorithm: A
    ) -> A.Distance? where A.Graph == Base {
        shortestDistance(until: { $0 == destination }, using: algorithm)
    }

    /// Returns the minimum cost from any source to a vertex that satisfies the predicate.
    ///
    /// The search tests vertices in settlement order. An unobserved built-in search
    /// stops before reading the matching vertex’s outgoing edges. An observer
    /// receives the complete visit before the predicate runs.
    /// Returns nil if the search ends before a match settles.
    @inlinable
    public func shortestDistance<A: MultiSourceSearchAlgorithm>(
        until isGoal: (Base.VertexDescriptor) -> Bool,
        using algorithm: A
    ) -> A.Distance? where A.Graph == Base {
        let visits = search(using: algorithm)
        if let finish = visits.finish {
            return visits.resolve(until: isGoal, includingPath: false, using: finish)?.distance
        }
        let match = visits.first { isGoal($0.currentVertex) }
        return graph.hasRunOut ? nil : match?.settledDistance
    }

    /// Reconstructs one shortest path from a nearest source. Unobserved built-in
    /// searches stop before expanding the destination, as for a single source.
    @inlinable
    public func shortestPath<A: MultiSourceSearchAlgorithm>(
        to destination: Base.VertexDescriptor,
        using algorithm: A
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? where A.Graph == Base {
        shortestPath(until: { $0 == destination }, using: algorithm)
    }

    /// Returns a shortest path from any source to the first matching vertex to settle.
    ///
    /// The path starts at the winning source. An unobserved built-in search skips
    /// the matching vertex’s outgoing edges. An observer receives the complete
    /// visit before the predicate runs. Returns nil if no match settles.
    @inlinable
    public func shortestPath<A: MultiSourceSearchAlgorithm>(
        until isGoal: (Base.VertexDescriptor) -> Bool,
        using algorithm: A
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? where A.Graph == Base {
        let visits = search(using: algorithm)
        if let finish = visits.finish {
            return visits.resolve(until: isGoal, includingPath: true, using: finish)?.path
        }
        let paths = visits.settledPaths()
        guard let match = paths.advance(until: isGoal) else { return nil }
        return paths.path(to: match.vertex)
    }
}

extension MultiSourceQueries where Base.VertexDescriptor: Hashable {
    /// Returns a path with the fewest edges from any of the sources, or nil if none reaches the destination.
    ///
    /// Each edge counts as one step, even if it carries a weight. Pass `weight:` to minimize a cost instead.
    /// The path starts at the source that it uses.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestPath(
        to destination: Base.VertexDescriptor
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        shortestPath(to: destination, using: .bfs())
    }

    /// Returns a path with the fewest edges from any source to a matching vertex.
    /// A matching source gives a path with zero edges. Returns nil if no match is reachable.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestPath(
        until isGoal: (Base.VertexDescriptor) -> Bool
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        shortestPath(until: isGoal, using: .bfs())
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        /// Returns the cheapest path from any of the sources using Dijkstra, or nil if none reaches the destination.
        ///
        /// The path starts at the source that it uses. Mark weights of a signed type with ``CostDefinition/nonnegative(_:)``.
        #if compiler(>=6.3)
            @export(implementation)
        #else
            @inlinable
        #endif
        public func shortestPath<Weight: NonnegativeWeight>(
            to destination: Base.VertexDescriptor,
            weight: CostDefinition<Base, Weight>
        ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
            shortestPath(to: destination, using: .dijkstra(weight: weight))
        }

        /// Returns a cheapest path from any source to a matching vertex using Dijkstra.
        /// The path identifies both the winning source and destination. Returns nil if no match settles.
        #if compiler(>=6.3)
            @export(implementation)
        #else
            @inlinable
        #endif
        public func shortestPath<Weight: NonnegativeWeight>(
            until isGoal: (Base.VertexDescriptor) -> Bool,
            weight: CostDefinition<Base, Weight>
        ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
            shortestPath(until: isGoal, using: .dijkstra(weight: weight))
        }
    #endif
}

extension ObservedAlgorithm: MultiSourceSearchAlgorithm where Base: MultiSourceSearchAlgorithm {
    // swift-format-ignore
    /// The cost of reaching a vertex from the winning origin.
    /// Generic callers can use `MultiSourceSearchAlgorithm.Distance`.
    @_implements(MultiSourceSearchAlgorithm, Distance)
    public typealias OriginDistance = Base.Distance

    // swift-format-ignore
    /// The settling search shared by the starting vertices.
    @_implements(MultiSourceSearchAlgorithm, SearchSequence)
    public typealias OriginSearchSequence = Base.SearchSequence

    /// Carries the observer into each independent iteration.
    @inlinable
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
    /// The graph that is searched.
    public typealias Graph = Base.SearchedGraph
    /// The vertices of the searched graph.
    public typealias Vertex = Base.Element.Vertex
    /// The edges of the searched graph.
    public typealias Edge = Base.Element.Edge
    /// The graph used for reconstruction.
    public let searchedGraph: Graph
    @usableFromInline let setup:
        (
            start: (AlgorithmObservation<Event>?) -> Base.Iterator?,
            distance: (Base.Element) -> Distance,
            isComplete: (Base.Iterator?) -> Bool
        )?

    // A one-shot query can consume a seeded frontier and its own predecessor
    // table. Resumable searches and client-defined visits keep using next().
    @usableFromInline typealias Goal = (distance: Distance, path: GraphPath<Vertex, Edge>?)
    @usableFromInline typealias Finish = (inout Base.Iterator, (Vertex) -> Bool, Bool) -> Goal?
    @usableFromInline var finish: Finish?

    @inlinable
    func resolve(until isGoal: (Vertex) -> Bool, includingPath: Bool, using finish: @escaping Finish) -> Goal? {
        guard !searchedGraph.hasRunOut, var iterator = setup?.start(nil), !searchedGraph.hasRunOut else { return nil }
        let result = finish(&iterator, isGoal, includingPath)
        return searchedGraph.hasRunOut ? nil : result
    }

    @inlinable
    init(interruptedIn graph: Graph) {
        searchedGraph = graph
        setup = nil
    }

    /// Adapts a strategy's seeded iterators to the distance type of its map queries.
    /// Each call to `start` must produce a fresh iterator, or nil for an empty search.
    /// Use this initializer when iteration always runs to completion unless cancelled.
    /// For a strategy with work limits, supply `isComplete` as well.
    @inlinable
    public init(
        searchedGraph: Graph,
        start: @escaping (AlgorithmObservation<Event>?) -> Base.Iterator?,
        distance: @escaping (Base.Element) -> Distance
    ) {
        self.init(searchedGraph: searchedGraph, start: start, distance: distance, isComplete: { _ in true })
    }

    /// Adapts a search that can stop before it exhausts the frontier.
    ///
    /// Each call to `start` must produce a fresh iterator. After a distance query
    /// finishes iterating, `isComplete` receives the final iterator, or nil if
    /// `start` returned nil. Return true for a completed search, including an
    /// empty source set, and false when a work limit stopped the search early.
    @inlinable
    public init(
        searchedGraph: Graph,
        start: @escaping (AlgorithmObservation<Event>?) -> Base.Iterator?,
        distance: @escaping (Base.Element) -> Distance,
        isComplete: @escaping (Base.Iterator?) -> Bool
    ) {
        self.searchedGraph = searchedGraph
        setup = (start, distance, isComplete)
    }

    /// A final label and its originating source.
    public struct Visit: SettledVisit {
        public let originPredecessors: ((Vertex) -> Edge?)?
        public let origin: Vertex
        public let currentVertex: Vertex
        public let settledDistance: Distance
        public let settledPredecessor: Edge?

        @inlinable
        init(
            originPredecessors: ((Vertex) -> Edge?)?,
            origin: Vertex,
            currentVertex: Vertex,
            settledDistance: Distance,
            settledPredecessor: Edge?
        ) {
            self.originPredecessors = originPredecessors
            self.origin = origin
            self.currentVertex = currentVertex
            self.settledDistance = settledDistance
            self.settledPredecessor = settledPredecessor
        }
    }

    /// Adapts the original iterator to nearest-source labels.
    public struct Iterator: IteratorProtocol {
        @usableFromInline let visits: MultiSourceVisits
        @usableFromInline var base: Base.Iterator?

        @inlinable
        init(visits: MultiSourceVisits, base: Base.Iterator?) {
            self.visits = visits
            self.base = base
        }

        @inlinable
        public mutating func next() -> Visit? {
            // Cancellation is task-local, but exhaustion belongs to the iterator.
            let result = advance()
            if result == nil { base = nil }
            return result
        }

        @inlinable
        mutating func advance() -> Visit? {
            guard !visits.searchedGraph.hasRunOut, let visit = base?.next(),
                !visits.searchedGraph.hasRunOut, let setup = visits.setup
            else { return nil }
            let vertex = visit.currentVertex
            guard !visits.searchedGraph.hasRunOut else { return nil }
            let edge = visit.settledPredecessor
            guard !visits.searchedGraph.hasRunOut else { return nil }
            let predecessors = visit.originPredecessors
            guard !visits.searchedGraph.hasRunOut else { return nil }
            let origin = visit.origin
            guard !visits.searchedGraph.hasRunOut else { return nil }
            let result = Visit(
                originPredecessors: predecessors,
                origin: origin,
                currentVertex: vertex,
                settledDistance: setup.distance(visit),
                settledPredecessor: edge
            )
            // Projecting the distance can itself cancel the search.
            return visits.searchedGraph.hasRunOut ? nil : result
        }
    }

    @inlinable
    public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator {
        // Seeding can invoke observers or hash roots. A partially seeded
        // frontier could choose the wrong origin if resumed in another task.
        guard !searchedGraph.hasRunOut, let base = setup?.start(observation), !searchedGraph.hasRunOut else {
            return Iterator(visits: self, base: nil)
        }
        return Iterator(visits: self, base: base)
    }

    @inlinable
    public func makeIterator() -> Iterator { makeIterator(observation: nil) }
}
