#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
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

        /// Counts may themselves enumerate client sequences. Reuse the vertex
        /// listing and check the size of the actual edge collection when possible.
        @usableFromInline
        struct Input<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> where Graph.VertexDescriptor: Hashable {
            @usableFromInline let graph: Graph
            @usableFromInline let vertices: [Graph.VertexDescriptor]?
            @usableFromInline let count: Int

            @inlinable
            init(_ graph: Graph) {
                self.graph = graph
                (vertices, count) = graph.countedVertices()
            }

            @inlinable
            func projection(minimumEdges: Int, stoppingAbove limit: Int) -> IndexedGraph<Graph.VertexDescriptor>? {
                guard !graph.hasRunOut else { return nil }
                if let vertices {
                    let edges = graph.edges()
                    if let collection = edges as? any RandomAccessCollection, collection.count < minimumEdges { return nil }
                    return indexed(graph, vertices: vertices, edges: edges, stoppingAbove: limit)
                }
                guard graph.edgeCount >= minimumEdges else { return nil }
                return indexed(graph, vertices: Array(graph.vertices()), edges: graph.edges(), stoppingAbove: limit)
            }
        }

        /// Builds simple adjacency, optionally stopping when enough distinct edges prove a density violation.
        @inlinable
        static func indexed<Graph>(
            _ graph: Graph,
            vertices: [Graph.VertexDescriptor],
            edges: Graph.Edges,
            stoppingAbove edgeLimit: Int = .max
        ) -> IndexedGraph<Graph.VertexDescriptor>?
        where
            Graph: IncidenceGraph & VertexListGraph & EdgeListGraph,
            Graph.VertexDescriptor: Hashable
        {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return nil }
            var indexOf: [Graph.VertexDescriptor: Int] = [:]
            indexOf.reserveCapacity(vertices.count)
            for (index, vertex) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return nil }
                indexOf[vertex] = index
            }

            let n = vertices.count
            var adjacency = Array(repeating: [Int](), count: n)
            var seen = Set<Int>()
            for edge in cancellation.elements(edges) {
                guard
                    let source = graph.source(of: edge),
                    !cancellation.hasRunOut,
                    let destination = graph.destination(of: edge),
                    !cancellation.hasRunOut,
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

            guard !cancellation.hasRunOut else { return nil }
            return IndexedGraph(vertices: vertices, indexOf: indexOf, adjacency: adjacency, edgeCount: seen.count)
        }

        @inlinable
        static func indexed<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>(
            _ graph: Graph,
            stopAtDensityViolation: Bool = false
        ) -> IndexedGraph<Graph.VertexDescriptor>? where Graph.VertexDescriptor: Hashable {
            let vertices = GraphCancellation(Graph.self).collected(graph.vertices())
            guard !graph.hasRunOut else { return nil }
            let limit = stopAtDensityViolation && vertices.count >= 3 ? maximumEdges(for: vertices.count) : Int.max
            return indexed(graph, vertices: vertices, edges: graph.edges(), stoppingAbove: limit)
        }

        /// The edge count refers to the underlying simple graph.
        @usableFromInline
        enum Decision {
            case interrupted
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
        static func decision<Graph>(_ input: Input<Graph>, countAllEdgesOnViolation: Bool = false) -> Decision
        where
            Graph: IncidenceGraph & VertexListGraph & EdgeListGraph,
            Graph.VertexDescriptor: Hashable
        {
            guard !input.graph.hasRunOut else { return .interrupted }
            let vertices = input.count
            // Every nonplanar simple graph has at least five vertices and nine edges.
            guard vertices >= 5 else { return .planar }
            let maximum = maximumEdges(for: vertices)
            guard let simple = input.projection(minimumEdges: 9, stoppingAbove: countAllEdgesOnViolation ? .max : maximum) else {
                return input.graph.hasRunOut ? .interrupted : .planar
            }
            if simple.edgeCount > maximum {
                return .densityViolation(vertices: vertices, edges: simple.edgeCount, maximum: maximum)
            }
            guard simple.edgeCount >= 9, !simple.adjacency.allSatisfy({ $0.count <= 2 }) else { return .planar }
            let planar = decideEmbeddingExistence(simple.adjacency)
            guard !input.graph.hasRunOut else { return .interrupted }
            return planar ? .planar : .nonplanar
        }

        @usableFromInline
        static func decideEmbeddingExistence(_ adjacency: [[Int]]) -> Bool {
            LeftRightPlanarity(n: adjacency.count, adj: adjacency).isPlanar()
        }
    }
#endif
