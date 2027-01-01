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
///
/// ## Topics
///
/// ### Reconstruct tied shortest paths
///
/// - ``allShortestPaths(from:to:)``
/// - ``allShortestPaths(from:to:weight:)``
/// - ``allShortestPaths(from:to:using:)``
///
/// ### Visit components
///
/// - ``connectedComponents()``
/// - ``connectedComponents(using:)``
/// - ``stronglyConnectedComponents()``
/// - ``stronglyConnectedComponents(using:)``
///
/// ### Find maximal cliques
///
/// - ``cliques()``
/// - ``cliques(using:)``
///
/// ### Search one source at a time
///
/// - ``shortestPathsForAllPairs(repeating:)``
/// - ``shortestDistancesForAllPairs(repeating:)``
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
    ///
    /// To limit the search itself, pass a configured strategy such as
    /// `.bfs().withinHops(3).recordingAllPredecessors()`. A subsequent
    /// `prefix(2)` limits the number of paths consumed. If a work budget
    /// interrupts the built-in search before it can establish all optimal
    /// predecessors, the sequence is empty. See <doc:UnderstandingLaziness>.
    @inlinable public func allShortestPaths<A: ShortestPathSequenceAlgorithm<Base, W>, W>(
        from source: Base.VertexDescriptor,
        to destination: Base.VertexDescriptor,
        using strategy: A
    ) -> LazyAlgorithmResults<GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>, A.Event> {
        .init(graph.shortestPathSequence(from: source, to: destination, using: strategy))
    }
}

extension LazyGraphQueries where Base.VertexDescriptor: Hashable {
    /// Yields paths with the fewest edges, even when edges store weights.
    ///
    /// On first demand, breadth-first search finds all optimal predecessors
    /// of the destination. Each subsequent request resumes reconstruction.
    /// Parallel edges can produce paths with the same vertices. Compare
    /// `path.edges` to distinguish them. An unreachable destination yields no paths.
    @inlinable public func allShortestPaths(
        from source: Base.VertexDescriptor,
        to destination: Base.VertexDescriptor
    ) -> LazyAlgorithmResults<GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>, BreadthFirstSearch<Base>.Event> {
        .init(graph.shortestPathSequence(from: source, to: destination))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        /// Yields minimum-cost simple paths using Dijkstra with nonnegative weights.
        ///
        /// The first request finishes the destination's cost level so that
        /// zero-cost edges can contribute ties. Filtering these paths can
        /// discard every match. To consider more expensive alternatives,
        /// use `allPaths(from:to:using:)` with Yen. See <doc:LazyQueries>.
        @inlinable public func allShortestPaths<Weight: NonnegativeWeight>(
            from source: Base.VertexDescriptor,
            to destination: Base.VertexDescriptor,
            weight: CostDefinition<Base, Weight>
        ) -> LazyAlgorithmResults<GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>, BacktrackingDijkstra<Base, Weight>.Event> {
            .init(graph.shortestPathSequence(from: source, to: destination, weight: weight))
        }
    #endif
}

extension LazyGraphQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
    /// Yields distances and predecessor edges for one source at a time.
    ///
    /// Use `repeating: .bfs()` to count hops. Check that the row's `status`
    /// is `.complete` before calling `row.path(to: destination)`. Each row
    /// retains the graph it searched. Use `row.unbound` for the saved data alone.
    /// A row can report `.negativeCycle` or `.incomplete` independently of
    /// other sources. For one status covering every source, call
    /// `graph.shortestPathsForAllPairs(repeating:)` directly.
    ///
    /// The first request opens the vertex list. Rows follow vertex order. An iterator can
    /// retain O(V + E) storage for single-pass edges. Within `withTaskCancellation`,
    /// cancellation ends iteration and discards the row in progress. See <doc:LazyQueries>.
    @inlinable public func shortestPathsForAllPairs<W: AdditiveArithmetic & Comparable>(
        repeating strategy: some SingleSourceShortestPathAlgorithm<Base, W>
    ) -> some LazySequenceProtocol & Sequence<BoundPaths<Base, W>> {
        graph.shortestPathRows(using: strategy).lazy
    }

    /// Yields distances from one source at a time without saving predecessor edges.
    ///
    /// Read `row.source` and `row[destination]`. Check `row.isComplete`
    /// before treating a missing distance as unreachable.
    /// Use ``shortestPathsForAllPairs(repeating:)`` to reconstruct routes or
    /// distinguish a negative cycle from an interrupted search.
    ///
    /// The first request opens the vertex list. Rows follow vertex order. An iterator can
    /// retain O(V + E) storage for single-pass edges. Within `withTaskCancellation`,
    /// cancellation ends iteration and discards the row in progress. See <doc:LazyQueries>.
    @inlinable public func shortestDistancesForAllPairs<D>(
        repeating strategy: some ShortestDistancesAlgorithm<Base, D>
    ) -> some LazySequenceProtocol & Sequence<DistanceRow<Base.VertexDescriptor, D>> {
        graph.distanceRows(using: strategy).lazy
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
        /// Indexes adjacency on first demand, then yields maximal cliques in
        /// Bron–Kerbosch discovery order. The first clique need not be the largest.
        /// The Cliques trait supplies this operation. An edge in either direction
        /// connects two members. Use `.requiringReciprocalEdges()` to require both.
        @inlinable public func cliques() -> LazyAlgorithmResults<[Base.VertexDescriptor], BronKerbosch<Base>.Event> {
            .init(graph.maximalCliques())
        }

        /// Yields maximal cliques that meet the strategy's membership and size requirements.
        /// With Bron–Kerbosch, `.minimumSize(_:)` and `.containing(_:)` let the
        /// algorithm prune branches before constructing a clique.
        @inlinable public func cliques<A: MaximalCliqueSequenceAlgorithm<Base>>(
            using strategy: A
        ) -> LazyAlgorithmResults<[Base.VertexDescriptor], A.Event> {
            .init(graph.maximalCliques(using: strategy))
        }
    #endif
}
