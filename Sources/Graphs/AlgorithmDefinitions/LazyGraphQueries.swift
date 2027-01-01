/// Graph queries that produce results on demand. Keep the graph and its inputs
/// stable during iteration. Each iterator starts an independent computation.
///
/// Choose a result with `graph.lazy`, then configure the algorithm as usual.
/// For example, `graph.lazy.allShortestPaths(from: a, to: b).filter(isOpen).prefix(2)`
/// reconstructs paths until two match or the ties run out. A prefix limits
/// the number of matches. The first request can still explore the whole graph.
///
/// See <doc:LazyQueries> for available strategies and <doc:UnderstandingLaziness>
/// for the work required before each result.
public struct LazyGraphQueries<Base: IncidenceGraph> {
    @usableFromInline let graph: Base

    @inlinable init(_ graph: Base) { self.graph = graph }
}

extension LazyGraphQueries: Sendable where Base: Sendable {}

extension IncidenceGraph {
    /// Selects queries whose results support lazy transformations such as
    /// `map` and `filter`. Selecting a query reads no graph data.
    ///
    /// The built-in queries delay their search until the first request. Keep
    /// the iterator to resume the same search. See <doc:LazyQueries>.
    ///
    /// If this graph also conforms to `Sequence`, an unqualified `graph.lazy`
    /// keeps Swift's sequence view. Chain a graph query to select this view.
    @_disfavoredOverload
    @inlinable public var lazy: LazyGraphQueries<Self> { .init(self) }
}

/// Observable results that defer transformations until an element is requested.
/// Attach observers before mapping or filtering to see the underlying algorithm's events.
/// An observer sees work for rejected candidates too. Repeating the iteration
/// repeats the work and its events, so the input must support another traversal.
/// See <doc:UnderstandingLaziness> for an example that counts reconstructed paths.
public struct LazyAlgorithmResults<Element, Event>: LazySequenceProtocol, AlgorithmObservationSequence {
    @usableFromInline let results: AlgorithmResults<Element, Event>

    @inlinable init(_ results: AlgorithmResults<Element, Event>) { self.results = results }

    /// Starts a fresh iteration without an observer.
    @inlinable public func makeIterator() -> AnyIterator<Element> {
        results.makeIterator()
    }

    /// Forwards events as the iterator requests results.
    @inlinable public func makeIterator(observation: AlgorithmObservation<Event>?) -> AnyIterator<Element> {
        results.makeIterator(observation: observation)
    }
}

extension ObservedAlgorithm: LazySequenceProtocol where Base: AlgorithmObservationSequence & LazySequenceProtocol {}

extension LazyGraphQueries {
    /// Reconstructs one tied shortest path at a time using a streaming strategy.
    /// The search must certify the optimal level before yielding the first path.
    @inlinable public func allShortestPaths<A: ShortestPathSequenceAlgorithm<Base, W>, W>(
        from source: Base.VertexDescriptor,
        to destination: Base.VertexDescriptor,
        using strategy: A
    ) -> LazyAlgorithmResults<GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>, A.Event> {
        .init(strategy.shortestPathSequence(from: source, to: destination, in: graph))
    }
}

extension LazyGraphQueries where Base.VertexDescriptor: Hashable {
    /// Finishes the destination's BFS level on first demand, then yields one
    /// minimum-hop path at a time. Parallel edges count separately.
    @inlinable public func allShortestPaths(
        from source: Base.VertexDescriptor,
        to destination: Base.VertexDescriptor
    ) -> LazyAlgorithmResults<GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>, BreadthFirstSearch<Base>.Event> {
        allShortestPaths(from: source, to: destination, using: .bfs().recordingAllPredecessors())
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        /// Finishes the destination's cost level with Dijkstra, including zero-cost
        /// ties, then yields one minimum-cost simple path at a time.
        @inlinable public func allShortestPaths<Weight: NonnegativeWeight>(
            from source: Base.VertexDescriptor,
            to destination: Base.VertexDescriptor,
            weight: CostDefinition<Base, Weight>
        ) -> LazyAlgorithmResults<GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>, BacktrackingDijkstra<Base, Weight>.Event> {
            allShortestPaths(from: source, to: destination, using: .backtrackingDijkstra(weight: weight))
        }
    #endif
}

extension LazyGraphQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
    /// Yields breadth-first predecessor trees in vertex order, counting one hop per edge.
    /// Each row keeps the graph for `path(to:)`, just as with `repeating: .bfs()`.
    /// With equatable edge descriptors, you can also call `tree()` on the row.
    /// The first request opens the vertex list. Each new iterator starts fresh.
    @inlinable public func shortestPathsForAllPairs()
        -> some LazySequenceProtocol & Sequence<BoundPaths<Base, Int>>
    {
        shortestPathsForAllPairs(repeating: .bfs())
    }

    /// Runs one search per requested source. Check each row's `status` before using its paths.
    ///
    /// The first request opens the vertex list. Rows follow vertex order. An iterator can
    /// retain O(V + E) storage for single-pass edges. Within `withTaskCancellation`,
    /// cancellation ends iteration and discards the row in progress. See <doc:LazyQueries>.
    @inlinable public func shortestPathsForAllPairs<W: AdditiveArithmetic & Comparable>(
        repeating strategy: some SingleSourceShortestPathAlgorithm<Base, W>
    ) -> some LazySequenceProtocol & Sequence<BoundPaths<Base, W>> {
        RowSources(graph, using: strategy) { graph.shortestPaths(from: $1, using: $0) }.lazy
    }

    /// Yields hop counts in vertex order, omitting unreachable destinations.
    /// Each requested source runs one BFS without storing predecessors.
    @inlinable public func shortestDistancesForAllPairs() -> some LazySequenceProtocol & Sequence<DistanceRow<Base.VertexDescriptor, Int>> {
        shortestDistancesForAllPairs(repeating: .bfs())
    }

    /// Runs one distance search per requested source. Check `isComplete` before
    /// treating a missing distance as unreachable.
    ///
    /// The first request opens the vertex list. Rows follow vertex order. An iterator can
    /// retain O(V + E) storage for single-pass edges. Within `withTaskCancellation`,
    /// cancellation ends iteration and discards the row in progress. See <doc:LazyQueries>.
    @inlinable public func shortestDistancesForAllPairs<D>(
        repeating strategy: some ShortestDistancesAlgorithm<Base, D>
    ) -> some LazySequenceProtocol & Sequence<DistanceRow<Base.VertexDescriptor, D>> {
        RowSources(graph, using: strategy, sparse: true) { strategy, source in
            var map = SparsePropertyMap<Base.VertexDescriptor, D>()
            let complete = graph.shortestDistances(from: source, storingIn: &map, using: strategy)
            return DistanceRow(source: source, distances: map.values, isComplete: complete)
        }.lazy
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
        /// Indexes adjacency on first demand, then yields maximal cliques in
        /// Bron–Kerbosch discovery order. The first clique need not be the largest.
        /// The Cliques trait supplies this operation. An edge in either direction
        /// connects two members. Use `.requiringReciprocalEdges()` to require both.
        @inlinable public func cliques() -> LazyAlgorithmResults<[Base.VertexDescriptor], BronKerbosch<Base>.Event> {
            cliques(using: .bronKerbosch())
        }

        /// Yields maximal cliques that meet the strategy's membership and size requirements.
        /// With Bron–Kerbosch, `.minimumSize(_:)` and `.containing(_:)` let the
        /// algorithm prune branches before constructing a clique.
        @inlinable public func cliques<A: MaximalCliqueSequenceAlgorithm<Base>>(
            using strategy: A
        ) -> LazyAlgorithmResults<[Base.VertexDescriptor], A.Event> {
            .init(strategy.maximalCliques(in: graph))
        }
    #endif
}
