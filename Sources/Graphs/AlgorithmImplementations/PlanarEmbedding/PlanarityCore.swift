/// Bridges the library's graph protocols to the integer-indexed `LeftRightPlanarity`
/// engine, and exposes the correct planarity decision that all public planarity APIs
/// delegate to.
@usableFromInline
enum PlanarityCore {
    /// An undirected, 0-indexed view of a graph: a stable vertex ordering, a
    /// vertex→index map, and a simple-graph adjacency list (self-loops and parallel
    /// edges removed, since neither affects planarity).
    @usableFromInline
    struct IndexedGraph<Vertex: Hashable> {
        @usableFromInline let vertices: [Vertex]
        @usableFromInline let indexOf: [Vertex: Int]
        @usableFromInline let adjacency: [[Int]]
        @usableFromInline let edgeCount: Int

        @inlinable
        init(vertices: [Vertex], indexOf: [Vertex: Int], adjacency: [[Int]], edgeCount: Int) {
            self.vertices = vertices
            self.indexOf = indexOf
            self.adjacency = adjacency
            self.edgeCount = edgeCount
        }
    }

    /// Builds simple adjacency, optionally stopping when enough distinct edges prove a density violation.
    @inlinable
    static func indexed<Graph>(
        _ graph: Graph,
        stoppingAbove edgeLimit: Int = .max
    ) -> IndexedGraph<Graph.VertexDescriptor>
    where
        Graph: IncidenceGraph & VertexListGraph & EdgeListGraph,
        Graph.VertexDescriptor: Hashable
    {
        let vertices = Array(graph.vertices())
        var indexOf: [Graph.VertexDescriptor: Int] = [:]
        indexOf.reserveCapacity(vertices.count)
        for (index, vertex) in vertices.enumerated() {
            indexOf[vertex] = index
        }

        let n = vertices.count
        var adjacency = Array(repeating: [Int](), count: n)
        var seen = Set<Int>()
        for edge in graph.edges() {
            guard
                let source = graph.source(of: edge),
                let destination = graph.destination(of: edge),
                let a = indexOf[source],
                let b = indexOf[destination],
                a != b
            else { continue }
            let key = a < b ? a * n + b : b * n + a
            guard seen.insert(key).inserted else { continue }
            adjacency[a].append(b)
            adjacency[b].append(a)
            if seen.count > edgeLimit { break }
        }

        return IndexedGraph(vertices: vertices, indexOf: indexOf, adjacency: adjacency, edgeCount: seen.count)
    }

    /// The edge count refers to the underlying simple graph.
    @usableFromInline
    enum Decision {
        case planar
        case densityViolation(vertices: Int, edges: Int, maximum: Int)
        case nonplanar

        @inlinable
        var isPlanar: Bool {
            if case .planar = self { return true }
            return false
        }
    }

    /// The density bound for a simple planar graph with at least three vertices.
    @inlinable
    static func maximumEdges(for vertices: Int) -> Int {
        3 * (vertices - 2)
    }

    @inlinable
    static func decision<Graph>(_ graph: Graph, countAllEdgesOnViolation: Bool = false) -> Decision
    where
        Graph: IncidenceGraph & VertexListGraph & EdgeListGraph,
        Graph.VertexDescriptor: Hashable
    {
        let vertices = graph.vertexCount
        // Every nonplanar simple graph has at least five vertices and nine edges.
        guard vertices >= 5, graph.edgeCount >= 9 else { return .planar }
        let maximum = maximumEdges(for: vertices)
        let simple = indexed(graph, stoppingAbove: countAllEdgesOnViolation ? .max : maximum)
        if simple.edgeCount > maximum {
            return .densityViolation(vertices: vertices, edges: simple.edgeCount, maximum: maximum)
        }
        guard simple.edgeCount >= 9, !simple.adjacency.allSatisfy({ $0.count <= 2 }) else { return .planar }
        return decideEmbeddingExistence(simple.adjacency) ? .planar : .nonplanar
    }

    @usableFromInline
    static func decideEmbeddingExistence(_ adjacency: [[Int]]) -> Bool {
        LeftRightPlanarity(n: adjacency.count, adj: adjacency).isPlanar()
    }

    @inlinable
    static func isPlanar<Graph>(_ graph: Graph) -> Bool
    where
        Graph: IncidenceGraph & VertexListGraph & EdgeListGraph,
        Graph.VertexDescriptor: Hashable
    {
        decision(graph).isPlanar
    }
}
