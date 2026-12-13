/// One finalized distance in a single-source search. Predecessors must settle before their children.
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
}

extension BreadthFirstSearch.Result: SettledVisit {
    /// Root of this breadth-first search.
    public var origin: Vertex { source }
    /// Minimum number of allowed steps.
    public var settledDistance: UInt { depth() }
    /// Tree edge into the current vertex.
    public var settledPredecessor: Edge? { predecessorEdge(of: currentVertex) }
}
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension Dijkstra.Result: SettledVisit {
        /// Root of this search.
        public var origin: Vertex { source }
        /// Final distance at extraction from the queue.
        public var settledDistance: Weight { currentDistance() }
        /// Final predecessor of the current vertex.
        public var settledPredecessor: Edge? { predecessorEdge(of: currentVertex) }
    }
#endif

/// An incremental distance map retaining one iterator and only finalized labels.
/// Queries share progress and synchronous observers. Confine to one execution context.
/// An unreachable key exhausts a finite search and may never return on an infinite graph.
public final class SettledPaths<Search: AlgorithmObservationSequence>: PropertyMap where Search.Element: SettledVisit {
    public typealias Key = Search.Element.Vertex
    public typealias Value = Search.Element.SettledDistance?
    public typealias Edge = Search.Element.Edge
    private let search: Search
    private var iterator: Search.Iterator?
    private var finished = false
    private var source: Key?
    private var labels: [Key: (distance: Search.Element.SettledDistance, edge: Edge?)] = [:]

    fileprivate init(_ search: Search) { self.search = search }

    /// Checks the settled prefix without advancing the search.
    public func hasReached(_ vertex: Key) -> Bool { labels[vertex] != nil }

    /// Advances only until the key settles. Cancelled reads discard the interrupted iterator.
    public subscript(key: Key) -> Value {
        if let label = labels[key] { return label.distance }
        guard !finished, !Task.isCancelled else { return nil }
        if iterator == nil { iterator = search.makeIterator() }
        while true {
            let visit = iterator?.next()
            if Task.isCancelled {
                iterator = nil
                labels.removeAll()
                source = nil
                return nil
            }
            guard let visit else {
                finished = true
                iterator = nil
                return nil
            }
            source = visit.origin
            labels[visit.currentVertex] = (visit.settledDistance, visit.settledPredecessor)
            if visit.currentVertex == key { return visit.settledDistance }
        }
    }

    /// Settles the destination if necessary, then reconstructs its path in the original graph.
    public func path(to destination: Key, in graph: some IncidenceGraph<Key, Edge>) -> Path<Key, Edge>? {
        guard self[destination] != nil, let source else { return nil }
        return Path(from: source, to: destination, in: graph, limit: labels.count) { labels[$0]?.edge }
    }
}

extension AlgorithmObservationSequence where Element: SettledVisit {
    /// Shares one search across queries, for example `graph.search(from: a, using: .bfs()).settledPaths()`.
    /// Use a stable graph and traversal policy for the lifetime of the index.
    public func settledPaths() -> SettledPaths<Self> { .init(self) }
}
