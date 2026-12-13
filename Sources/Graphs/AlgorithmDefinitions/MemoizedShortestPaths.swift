extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Lazily saves one search per source and each path requested through the cache.
    ///
    /// The cache holds this graph value and strategy. Create a new cache after editing
    /// a value-type graph. Invalidate cached results when shared data or weights change.
    public func memoizedShortestPaths<Algorithm: SingleSourceShortestPathAlgorithm>(
        using algorithm: Algorithm
    ) -> MemoizedShortestPaths<Algorithm> where Algorithm.Graph == Self {
        MemoizedShortestPaths(graph: self, algorithm: algorithm)
    }
}

/// A reusable shortest-path cache bound to a graph and a single-source strategy.
///
/// The first query for a source runs the entire search. Only searches emit algorithm
/// events. Each source retains its distances and predecessors until invalidation.
/// Paths requested through `path(from:to:)` also retain their edge arrays. To avoid
/// storing those arrays, reconstruct paths from `shortestPaths(from:)` yourself.
///
/// References share the same cache. Use it from one execution context at a time.
public final class MemoizedShortestPaths<Algorithm: SingleSourceShortestPathAlgorithm> {
    /// The graph's vertex descriptor.
    public typealias Vertex = Algorithm.Graph.VertexDescriptor
    /// The graph's edge descriptor.
    public typealias Edge = Algorithm.Graph.EdgeDescriptor
    /// The saved distances and predecessor edges for one source.
    public typealias Result = SingleSourceShortestPaths<Vertex, Edge, Algorithm.Weight>

    private final class Entry {
        let result: Result
        var paths: [Vertex: Path<Vertex, Edge>] = [:]

        init(_ result: Result) {
            self.result = result
        }
    }

    private let graph: Algorithm.Graph
    private let algorithm: Algorithm
    private var entries: [Vertex: Entry] = [:]

    fileprivate init(graph: Algorithm.Graph, algorithm: Algorithm) {
        self.graph = graph
        self.algorithm = algorithm
    }

    private func entry(from source: Vertex) -> Entry {
        if let saved = entries[source] { return saved }
        let entry = Entry(graph.shortestPaths(from: source, using: algorithm))
        if !graph.hasRunOut { entries[source] = entry }
        return entry
    }

    /// Returns the full single-source result, including any negative-cycle indication.
    public func shortestPaths(from source: Vertex) -> Result {
        entry(from: source).result
    }

    /// Returns the strategy's recorded cost, or nil if the destination has no entry.
    public func distance(from source: Vertex, to destination: Vertex) -> Cost<Algorithm.Weight>? {
        shortestPaths(from: source).distance(to: destination)
    }

    /// Reconstructs a path once per pair. Subsequent lookups take expected constant time.
    public func path(from source: Vertex, to destination: Vertex) -> Path<Vertex, Edge>? {
        let entry = entry(from: source)
        if let saved = entry.paths[destination] { return saved }
        let path = entry.result.path(to: destination, in: graph)
        entry.paths[destination] = path
        return path
    }

    /// Discards the search and all paths starting at this source.
    public func invalidate(from source: Vertex) {
        entries[source] = nil
    }

    /// Discards all saved searches and paths.
    public func invalidate() {
        entries.removeAll()
    }
}
