import DequeModule

/// A graph whose edges take time to load, such as the links of a web page.
///
/// Supply an async function that returns what a vertex leads to. Explore the graph with a search, find the shortest or cheapest path, or
/// load part of it into an ``InlineGraph`` to use any algorithm.
///
/// ```swift
/// let site = AsyncIncidenceGraph { (page: URL) in try await links(on: page) }
///
/// for try await visit in site.search(from: home, maximumDepth: 2) {
///     print(visit.depth, visit.currentVertex)
/// }
/// let map = try await site.snapshot(from: home, maximumDepth: 2)
/// print(map.stronglyConnectedComponents(using: .tarjan()).componentCount)
/// ```
///
/// Each search loads a vertex once. To go on when a load fails, catch the error in your function and return no edges.
public struct AsyncIncidenceGraph<Vertex: Hashable & Sendable, Edge: EdgeProtocol<Vertex> & Sendable>: Sendable {
    /// Loads the outgoing edges of a vertex.
    public let edgeProvider: @Sendable (Vertex) async throws -> [Edge]

    /// Creates a graph from a function that loads the outgoing edges of a vertex.
    public init(edges: @escaping @Sendable (Vertex) async throws -> [Edge]) {
        self.edgeProvider = edges
    }

    /// Creates a graph from a function that loads the vertices a vertex leads to.
    public init(neighbors: @escaping @Sendable (Vertex) async throws -> [Vertex]) where Edge == SimpleEdge<Vertex> {
        self.edgeProvider = { source in
            try await neighbors(source).map { SimpleEdge(source: source, destination: $0) }
        }
    }
}

extension AsyncIncidenceGraph {
    /// Visits every vertex within reach, nearest first.
    ///
    /// The order is the one of a breadth-first search, whichever load finishes first. While you handle a visit, the search loads the
    /// next vertices ahead. Leaving the loop or cancelling its task cancels those loads. A load that throws ends the search.
    ///
    /// - Parameters:
    ///   - source: The vertex to start from.
    ///   - maximumDepth: The largest number of edges to follow from the source. The search visits vertices at this depth without loading
    ///     their edges. There is no limit by default, so an endless graph needs one, or a loop that ends.
    ///   - maxConcurrentLoads: The largest number of vertices to load at once, at least one.
    /// - Returns: The visits as an async sequence. Each iteration starts a new search.
    public func search(from source: Vertex, maximumDepth: Int = .max, maxConcurrentLoads: Int = 4) -> AsyncBreadthFirstSearch<Vertex, Edge> {
        AsyncBreadthFirstSearch(graph: self, source: source, maximumDepth: maximumDepth, maxConcurrentLoads: maxConcurrentLoads)
    }

    /// Returns a path with the fewest edges to a destination, or nil if it is out of reach.
    ///
    /// The search ends as soon as it discovers the destination, without loading the destination's edges.
    ///
    /// - Parameters:
    ///   - source: The vertex to start from.
    ///   - destination: The vertex to find.
    ///   - maximumDepth: The largest number of edges the path can have.
    ///   - maxConcurrentLoads: The largest number of vertices to load at once, at least one.
    /// - Returns: The path, or nil.
    /// - Throws: The first error from the function that loads the edges, or `CancellationError`.
    public func shortestPath(
        from source: Vertex,
        to destination: Vertex,
        maximumDepth: Int = .max,
        maxConcurrentLoads: Int = 4
    ) async throws -> Path<Vertex, Edge>? {
        try await shortestPath(from: source, until: { $0 == destination }, maximumDepth: maximumDepth, maxConcurrentLoads: maxConcurrentLoads)
    }

    /// Returns a path with the fewest edges to a vertex that matches a condition, or nil if none is within reach.
    ///
    /// The search ends as soon as it discovers a match, without loading the edges of that vertex.
    ///
    /// - Parameters:
    ///   - source: The vertex to start from. If it matches, the path has no edges.
    ///   - condition: Whether a vertex is a destination.
    ///   - maximumDepth: The largest number of edges the path can have.
    ///   - maxConcurrentLoads: The largest number of vertices to load at once, at least one.
    /// - Returns: The path, or nil.
    /// - Throws: The first error from the function that loads the edges, or `CancellationError`.
    public func shortestPath(
        from source: Vertex,
        until condition: @Sendable (Vertex) -> Bool,
        maximumDepth: Int = .max,
        maxConcurrentLoads: Int = 4
    ) async throws -> Path<Vertex, Edge>? {
        if condition(source) { return Path(source: source, destination: source, vertices: [source], edges: []) }
        var search = search(from: source, maximumDepth: maximumDepth, maxConcurrentLoads: maxConcurrentLoads)
        search.loadsDuringVisits = false
        var predecessors: [Vertex: Edge] = [:]
        for try await visit in search {
            predecessors[visit.currentVertex] = visit.predecessorEdge
            guard let last = visit.outgoingEdges.first(where: { condition($0.destination) }) else { continue }
            var edges = [last]
            while let edge = predecessors[edges[edges.count - 1].source] { edges.append(edge) }
            edges.reverse()
            return Path(source: source, destination: last.destination, vertices: [source] + edges.map(\.destination), edges: edges)
        }
        return nil
    }

    /// Loads everything within reach into a graph that works with every algorithm.
    ///
    /// The vertices are in the order of a breadth-first search.
    ///
    /// - Parameters:
    ///   - source: The vertex to start from.
    ///   - maximumDepth: The largest number of edges to follow from the source. Vertices at this depth are in the graph without their edges.
    ///   - maxConcurrentLoads: The largest number of vertices to load at once, at least one.
    /// - Returns: The vertices and edges the search loaded.
    /// - Throws: The first error from the function that loads the edges, or `CancellationError`.
    public func snapshot(from source: Vertex, maximumDepth: Int = .max, maxConcurrentLoads: Int = 4) async throws -> InlineGraph<Vertex, Edge> {
        var vertices: [Vertex] = []
        var edges: [Edge] = []
        for try await visit in search(from: source, maximumDepth: maximumDepth, maxConcurrentLoads: maxConcurrentLoads) {
            vertices.append(visit.currentVertex)
            edges += visit.outgoingEdges
        }
        return InlineGraph(vertices: vertices, edges: edges)
    }
}

/// The visits of a breadth-first search that loads edges as it goes. Create it with ``AsyncIncidenceGraph/search(from:maximumDepth:maxConcurrentLoads:)``.
public struct AsyncBreadthFirstSearch<Vertex: Hashable & Sendable, Edge: EdgeProtocol<Vertex> & Sendable>: AsyncSequence, Sendable {
    public typealias Element = Visit

    /// A vertex and what the search knows about it.
    public struct Visit: Sendable {
        /// The visited vertex.
        public let currentVertex: Vertex
        /// The number of edges on a shortest path from the source.
        public let depth: Int
        /// The edge that led here, or nil for the source.
        public let predecessorEdge: Edge?
        /// The edges that leave this vertex. Empty at the maximum depth, where the search does not load them.
        public let outgoingEdges: [Edge]
    }

    let graph: AsyncIncidenceGraph<Vertex, Edge>
    let source: Vertex
    let maximumDepth: Int
    let maxConcurrentLoads: Int
    /// Whether to load new discoveries while the caller handles a visit. A path search looks for its destination among them first.
    var loadsDuringVisits = true

    init(graph: AsyncIncidenceGraph<Vertex, Edge>, source: Vertex, maximumDepth: Int, maxConcurrentLoads: Int) {
        precondition(maximumDepth >= 0, "The maximum depth cannot be negative")
        precondition(maxConcurrentLoads > 0, "At least one vertex must be able to load")
        self.graph = graph
        self.source = source
        self.maximumDepth = maximumDepth
        self.maxConcurrentLoads = maxConcurrentLoads
    }

    /// Starts a new search.
    public func makeAsyncIterator() -> AsyncIterator {
        AsyncIterator(self)
    }

    /// The state of one search.
    public struct AsyncIterator: AsyncIteratorProtocol {
        private struct Discovery {
            var vertex: Vertex
            var depth: Int
            var predecessorEdge: Edge?
            var load: Task<[Edge], any Error>?
        }

        /// Cancels the loads in progress when the loop ends early and drops the iterator.
        private final class Queue {
            var discoveries: Deque<Discovery>
            var discovered: Set<Vertex>

            init(source: Vertex) {
                discoveries = [Discovery(vertex: source, depth: 0)]
                discovered = [source]
            }

            func cancel() {
                for discovery in discoveries { discovery.load?.cancel() }
                discoveries.removeAll()
            }

            deinit { cancel() }
        }

        private let search: AsyncBreadthFirstSearch
        private let queue: Queue

        fileprivate init(_ search: AsyncBreadthFirstSearch) {
            self.search = search
            queue = Queue(source: search.source)
        }

        /// Waits for the edges of the next vertex. Returns nil when the search is over, also after it threw an error.
        public mutating func next() async throws -> Visit? {
            do {
                try Task.checkCancellation()
                startLoads()
                guard let next = queue.discoveries.first else { return nil }
                var edges: [Edge] = []
                if let load = next.load {
                    edges = try await withTaskCancellationHandler {
                        try await load.value
                    } onCancel: {
                        load.cancel()
                    }
                    // The function that loads the edges can ignore the cancellation.
                    try Task.checkCancellation()
                }
                queue.discoveries.removeFirst()
                for edge in edges where queue.discovered.insert(edge.destination).inserted {
                    queue.discoveries.append(Discovery(vertex: edge.destination, depth: next.depth + 1, predecessorEdge: edge))
                }
                if search.loadsDuringVisits { startLoads() }
                return Visit(currentVertex: next.vertex, depth: next.depth, predecessorEdge: next.predecessorEdge, outgoingEdges: edges)
            } catch {
                queue.cancel()
                throw error
            }
        }

        /// Loads the vertices at the front of the queue, so no more than the limit are loading or waiting to be visited.
        private func startLoads() {
            for index in queue.discoveries.indices.prefix(search.maxConcurrentLoads) {
                guard queue.discoveries[index].load == nil, queue.discoveries[index].depth < search.maximumDepth else { continue }
                let vertex = queue.discoveries[index].vertex
                queue.discoveries[index].load = Task { [load = search.graph.edgeProvider] in try await load(vertex) }
            }
        }
    }
}
