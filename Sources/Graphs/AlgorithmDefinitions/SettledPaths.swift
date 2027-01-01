import HashTreeCollections

/// One finalized distance in a search. Predecessors must settle before their children.
public protocol SettledVisit {
    /// Vertex descriptor in the searched graph.
    associatedtype Vertex: Hashable
    /// Edge descriptor in the searched graph.
    associatedtype Edge
    /// The accumulated distance type.
    associatedtype SettledDistance
    /// Root of the search.
    var origin: Vertex { get }
    /// Vertex whose distance is now final.
    var currentVertex: Vertex { get }
    /// Final distance of the current vertex.
    var settledDistance: SettledDistance { get }
    /// Edge into this vertex, absent at the source.
    var settledPredecessor: Edge? { get }
    /// The predecessor tree for this origin when different roots can traverse the same vertex.
    /// Each snapshot includes earlier paths from this origin. A shared tree needs no override.
    var originPredecessors: ((Vertex) -> Edge?)? { get }
}

extension BreadthFirstSearchVisits.Visit: SettledVisit {
    /// Root of this breadth-first search.
    @inlinable
    public var origin: Vertex { source }
    /// Minimum number of allowed steps.
    @inlinable
    public var settledDistance: Int { Int(depth()) }
    /// Tree edge into the current vertex.
    @inlinable
    public var settledPredecessor: Edge? { predecessorEdge(of: currentVertex) }

    @inlinable
    public var originPredecessors: ((Vertex) -> Edge?)? {
        guard case .discoveries(let discoveries) = storage, discoveries.forest != nil else { return nil }
        let tree = discoveries.vertices
        return { tree[$0]?.predecessor }
    }
}
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension DijkstraVisits.Visit: SettledVisit {
        /// Root of this search.
        @inlinable
        public var origin: Vertex { source }
        /// Final distance at extraction from the queue.
        @inlinable
        public var settledDistance: Weight { currentDistance() }
        /// Final predecessor of the current vertex.
        @inlinable
        public var settledPredecessor: Edge? { predecessorEdge(of: currentVertex) }
    }
#endif

extension SettledVisit {
    /// By default every winning route follows the settled predecessors.
    @inlinable
    public var originPredecessors: ((Vertex) -> Edge?)? { nil }
}

/// An incremental distance map retaining one iterator and only finalized labels.
/// Queries share progress and synchronous observers. Confine to one execution context.
/// An observer can read earlier settled labels. A nested query for a vertex that
/// has not settled yet returns nil without advancing the active iterator.
/// During key hashing or equality inside a label lookup or update, nested
/// queries see no labels until the table access finishes.
/// An unreachable key exhausts a finite search and may never return on an infinite graph.
public final class SettledPaths<Search: AlgorithmObservationSequence>: PropertyMap where Search.Element: SettledVisit {
    public typealias Key = Search.Element.Vertex
    public typealias Value = Search.Element.SettledDistance?
    /// The edges of the searched graph.
    public typealias Edge = Search.Element.Edge
    @usableFromInline let search: Search
    @usableFromInline let checksCancellation: Bool
    @usableFromInline var iterator: Search.Iterator?
    @usableFromInline
    enum Phase {
        case ready, advancing, accessingTables, finished
    }

    @usableFromInline var phase = Phase.ready
    @usableFromInline var trees: [Key: (Key) -> Edge?] = [:]
    @usableFromInline typealias Label = (distance: Search.Element.SettledDistance, edge: Edge?, origin: Key)
    @usableFromInline var labels: [Key: Label] = [:]

    @inlinable
    init(_ search: Search) {
        self.search = search
        // A graph-bound search follows the graph's opt-in. Other sequences can
        // end early on cancellation without exposing a graph to check.
        checksCancellation = (Search.self as? any SettledSearch.Type)?.usesCancellableGraph ?? true
    }

    // A client key can trigger another query while a dictionary is hashing
    // or comparing it. That query must not start a write during this read.
    @inlinable
    func readTable<T>(_ lookup: () -> T?) -> T? {
        guard phase != .accessingTables else { return nil }
        let previous = phase
        phase = .accessingTables
        defer { phase = previous }
        return lookup()
    }

    /// Checks the settled prefix without advancing the search.
    @inlinable
    public func hasReached(_ vertex: Key) -> Bool { readTable { labels[vertex] } != nil }

    /// Advances only until the key settles. Cancellation during a cached read preserves the settled prefix.
    @inlinable
    public subscript(key: Key) -> Value { label(for: key)?.distance }

    @inlinable
    func label(for key: Key, checkingCancellation: Bool = false) -> Label? {
        let enabled = checksCancellation || checkingCancellation
        var interrupted: Bool { enabled && Task.isCancelled }

        guard !interrupted else { return nil }
        let cached = readTable { labels[key] }
        guard !interrupted else { return nil }
        if let cached { return cached }
        return advance(until: { $0 == key }, checkingCancellation: enabled)?.label
    }

    // Consume this iterator once, keeping the winning tree for path reconstruction.
    @inlinable
    func advance(until isGoal: (Key) -> Bool, checkingCancellation: Bool = false) -> (vertex: Key, label: Label)? {
        let enabled = checksCancellation || checkingCancellation
        var interrupted: Bool { enabled && Task.isCancelled }
        guard !interrupted else { return nil }
        // Seeding can notify observers before makeIterator() returns. Only
        // the outer query may start or resume iteration.
        guard phase == .ready else { return nil }
        phase = .advancing
        defer { if phase != .finished { phase = .ready } }
        if iterator == nil { iterator = search.makeIterator() }
        while !interrupted {
            let visit = iterator?.next()
            guard !interrupted else { break }
            guard let visit else {
                phase = .finished
                iterator = nil
                return nil
            }

            // A client can compute these properties on demand. Publish one consistent
            // label only after the whole visit has been read.
            let vertex = visit.currentVertex
            guard !interrupted else { break }
            let origin = visit.origin
            guard !interrupted else { break }
            let predecessors = visit.originPredecessors
            guard !interrupted else { break }
            let edge = visit.settledPredecessor
            guard !interrupted else { break }
            let distance = visit.settledDistance
            guard !interrupted else { break }
            // Hashing a key can call back into this index during an exclusive
            // dictionary mutation. Keep both tables unavailable until it ends.
            phase = .accessingTables
            if let predecessors {
                trees[origin] = predecessors
                guard !interrupted else { break }
            }
            let label = (distance: distance, edge: edge, origin: origin)
            labels[vertex] = label
            phase = .advancing
            guard !interrupted else { break }
            if isGoal(vertex) {
                guard !interrupted else { break }
                return (vertex, label)
            }
        }

        phase = .accessingTables
        iterator = nil
        labels.removeAll()
        trees.removeAll()
        return nil
    }

    /// Settles the destination if necessary, then reads its winning root without building a path.
    @inlinable
    public func origin(of destination: Key) -> Key? {
        label(for: destination)?.origin
    }

    /// Settles the destination if necessary, then reconstructs its path in the original graph.
    /// Either graph can opt into task cancellation. An interruption during reconstruction
    /// leaves the settled labels available to later queries.
    @inlinable
    public func path(to destination: Key, in graph: some IncidenceGraph<Key, Edge>) -> GraphPath<Key, Edge>? {
        path(to: destination, in: graph, reversed: false)
    }

    @inlinable
    func path(to destination: Key, in graph: some IncidenceGraph<Key, Edge>, reversed: Bool) -> GraphPath<Key, Edge>? {
        let explicit = GraphCancellation(type(of: graph))
        guard let source = label(for: destination, checkingCancellation: explicit.enabled)?.origin else { return nil }

        func reconstruct<G: IncidenceGraph<Key, Edge>>(in graph: G) -> GraphPath<Key, Edge>? {
            if let tree = readTable({ trees[source] }) {
                return GraphPath(from: source, to: destination, in: graph, limit: labels.count, reversed: reversed, predecessor: tree)
            }
            return GraphPath(from: source, to: destination, in: graph, limit: labels.count, reversed: reversed) { vertex in
                readTable { labels[vertex]?.edge }
            }
        }

        if checksCancellation && !explicit.enabled {
            return reconstruct(in: CancellableGraphView(base: graph))
        }
        return reconstruct(in: graph)
    }
}

extension SettledPaths: ConditionalMemoization {
    @usableFromInline var canMemoize: (() -> Bool)? {
        { self.phase == .ready || self.phase == .finished }
    }
}

extension AlgorithmObservationSequence where Element: SettledVisit {
    /// Shares one search across queries, for example `graph.search(from: a, using: .bfs()).settledPaths()`.
    /// Use a stable graph and traversal policy for the lifetime of the index.
    @inlinable
    public func settledPaths() -> SettledPaths<Self> { .init(self) }
}

/// A settling search that retains the graph used to interpret predecessor edges.
public protocol SettledSearch: AlgorithmObservationSequence where Element: SettledVisit {
    /// The graph that produced the visits.
    associatedtype SearchedGraph: IncidenceGraph<Element.Vertex, Element.Edge>
    /// The original graph, including any views applied before searching.
    var searchedGraph: SearchedGraph { get }
}

extension SettledSearch {
    @inlinable static var usesCancellableGraph: Bool { GraphCancellation(SearchedGraph.self).enabled }
}

extension BreadthFirstSearchVisits: SettledSearch {
    /// The graph used for this breadth-first search.
    @inlinable
    public var searchedGraph: Graph { graph }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension DijkstraVisits: SettledSearch {
        /// The graph used for this Dijkstra search.
        @inlinable
        public var searchedGraph: Graph { graph }
    }
#endif

extension ObservedAlgorithm: SettledSearch where Base: SettledSearch {
    /// The graph of the observed search.
    @inlinable
    public var searchedGraph: Base.SearchedGraph { base.searchedGraph }
}

extension SettledPaths {
    /// Advances the shared search only until the destination settles or the search ends.
    @inlinable
    public func distance(to destination: Key) -> Value { self[destination] }
}

extension SettledPaths where Search: SettledSearch {
    /// Settles the destination if necessary and reconstructs its path in the original graph.
    @inlinable
    public func path(to destination: Key) -> GraphPath<Key, Edge>? {
        path(to: destination, in: search.searchedGraph)
    }

    /// Projects destinations to paths, sharing this search across all reads.
    /// Each read reconstructs the path. Apply `memoized()` to retain requested paths.
    /// Temporary misses inside search observers are never cached.
    @inlinable
    public func paths() -> ComputedPropertyMap<Key, GraphPath<Key, Edge>?> {
        .init(canMemoize: canMemoize) { self.path(to: $0) }
    }
}

extension SettledSearch where SearchedGraph: VertexListGraph {
    /// Saves only final visits. Vertices beyond a budget retain infinite distances.
    @inlinable
    func savedPaths<Weight: AdditiveArithmetic & Comparable>(
        from source: Element.Vertex,
        listing: [Element.Vertex]? = nil,
        distance: (Element.SettledDistance) -> Weight,
        exhausted: (Iterator) -> Bool = { _ in true }
    ) -> SingleSourceShortestPaths<Element.Vertex, Element.Edge, Weight> {
        let cancellation = GraphCancellation(SearchedGraph.self)
        var (distances, order) = searchedGraph.initialPathDistances(sharing: listing, as: Weight.self)
        // Creating the iterator can enqueue the root and announce its discovery.
        guard !cancellation.hasRunOut else {
            return .init(source: source, distances: [:], predecessors: [:], status: .incomplete)
        }
        var predecessors: [Element.Vertex: Element.Edge?] = [:]
        var iterator = makeIterator()
        while let visit = iterator.next(), !cancellation.hasRunOut {
            // Both lookups can hash a client vertex. Finish reading the label before publishing either field.
            let vertex = visit.currentVertex
            let cost = distance(visit.settledDistance)
            guard !cancellation.hasRunOut else { break }
            let predecessor = visit.settledPredecessor
            guard !cancellation.hasRunOut else { break }
            distances[vertex] = .finite(cost)
            predecessors[vertex] = predecessor
        }
        return .init(
            source: source,
            distances: distances,
            predecessors: predecessors,
            status: !cancellation.hasRunOut && exhausted(iterator) ? .complete : .incomplete
        ).savingListing(order)
    }
}

extension SettledPaths {
    /// Settles the vertex on demand and returns its incoming tree edge without constructing a path.
    /// Roots and unreachable vertices have no incoming tree edge.
    @inlinable
    public func predecessorEdge(of vertex: Key) -> Edge? {
        label(for: vertex)?.edge
    }
}

extension LazyGraphQueries {
    /// Shares a settling search across requests for distances and paths from one source.
    ///
    /// The first lookup advances until its destination settles or the search ends.
    /// Later lookups reuse settled labels and resume the same iterator as needed.
    /// An unreachable destination can exhaust the reachable graph. On an infinite
    /// graph such a lookup may never return. Use `hasReached(_:)` to inspect
    /// the settled prefix without advancing.
    ///
    /// Keep the graph and costs stable. Copies share progress in one execution
    /// context. Each new call creates an independent index. See <doc:ReusingResults>.
    @inlinable
    public func shortestPaths<A: SearchAlgorithm<Base>>(
        from source: Base.VertexDescriptor,
        using strategy: A
    ) -> SettledPaths<A.SearchSequence> where A.SearchSequence: SettledSearch, A.SearchSequence.SearchedGraph == Base {
        graph.search(from: source, using: strategy).settledPaths()
    }
}

extension LazyGraphQueries where Base.VertexDescriptor: Hashable {
    /// Counts hops with one resumable breadth-first search, ignoring stored costs.
    /// Use `shortestPaths(from:using:)` with Dijkstra to minimize nonnegative costs.
    @inlinable
    public func shortestPaths(from source: Base.VertexDescriptor) -> SettledPaths<BreadthFirstSearchVisits<Base>> {
        shortestPaths(from: source, using: .bfs())
    }
}
