#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    /// Bridges the library's graph protocols to the integer-indexed `LeftRightPlanarity`
    /// engine, and exposes the correct planarity decision that all public planarity APIs
    /// delegate to.
    @usableFromInline
    enum PlanarityCore {
        /// The underlying simple undirected graph in first encounter order.
        @usableFromInline
        struct IndexedGraph<Vertex: Hashable> {
            @usableFromInline let vertices: [Vertex]
            @usableFromInline let adjacency: [[Int]]
            @usableFromInline let edgeCount: Int

            @inlinable
            init(vertices: [Vertex], adjacency: [[Int]], edgeCount: Int) {
                self.vertices = vertices
                self.adjacency = adjacency
                self.edgeCount = edgeCount
            }
        }

        /// Counts may themselves enumerate client sequences. Reuse the vertex
        /// listing and check the size of the actual edge collection when possible.
        @usableFromInline
        struct Input<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> where Graph.VertexDescriptor: Hashable {
            @usableFromInline let graph: Graph
            @usableFromInline let index: DescriptorIndex<Graph.VertexDescriptor>?
            @usableFromInline let count: Int

            @inlinable
            init(_ graph: Graph) {
                self.graph = graph
                // Families with independent counts can rule out a violation without enumerating vertices.
                let index = Graph.self is any IndependentListCounts.Type ? nil : graph.vertexIndex()
                self.index = index
                count = index?.descriptors.count ?? graph.vertexCount
            }

            @inlinable
            func projection(minimumEdges: Int, stoppingAbove limit: Int) -> IndexedGraph<Graph.VertexDescriptor>? {
                guard !graph.hasRunOut else { return nil }
                if let index {
                    let edges = graph.edges()
                    if let collection = edges as? any RandomAccessCollection, collection.count < minimumEdges { return nil }
                    return indexed(graph, index: index, edges: edges, stoppingAbove: limit)
                }
                guard graph.edgeCount >= minimumEdges else { return nil }
                return indexed(graph, index: graph.vertexIndex(), edges: graph.edges(), stoppingAbove: limit)
            }
        }

        /// Builds simple adjacency, optionally stopping when enough distinct edges prove a density violation.
        @inlinable
        static func indexed<Graph>(
            _ graph: Graph,
            index: DescriptorIndex<Graph.VertexDescriptor>,
            edges: Graph.Edges,
            stoppingAbove edgeLimit: Int = .max
        ) -> IndexedGraph<Graph.VertexDescriptor>?
        where
            Graph: IncidenceGraph & VertexListGraph & EdgeListGraph,
            Graph.VertexDescriptor: Hashable
        {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return nil }
            let n = index.descriptors.count
            var adjacency = Array(repeating: [Int](), count: n)
            var seen = Set<Int>()
            for edge in cancellation.elements(edges) {
                guard
                    let source = graph.source(of: edge),
                    !cancellation.hasRunOut,
                    let destination = graph.destination(of: edge),
                    !cancellation.hasRunOut,
                    let a = index[source],
                    let b = index[destination],
                    a != b
                else { continue }
                let key = a < b ? a * n + b : b * n + a
                guard seen.insert(key).inserted else { continue }
                adjacency[a].append(b)
                adjacency[b].append(a)
                if seen.count > edgeLimit { break }
            }

            guard !cancellation.hasRunOut else { return nil }
            return IndexedGraph(vertices: index.descriptors.elements, adjacency: adjacency, edgeCount: seen.count)
        }

        @inlinable
        static func indexed<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>(
            _ graph: Graph,
            stopAtDensityViolation: Bool = false
        ) -> IndexedGraph<Graph.VertexDescriptor>? where Graph.VertexDescriptor: Hashable {
            let index = graph.vertexIndex()
            guard !graph.hasRunOut else { return nil }
            let count = index.descriptors.count
            let limit = stopAtDensityViolation && count >= 3 ? maximumEdges(for: count) : Int.max
            return indexed(graph, index: index, edges: graph.edges(), stoppingAbove: limit)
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
