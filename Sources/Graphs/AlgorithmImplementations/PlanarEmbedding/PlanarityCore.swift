#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import OrderedCollections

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
        struct Input<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
            @usableFromInline let graph: Graph
            @usableFromInline let index: DescriptorIndex<Graph.VertexDescriptor>?
            @usableFromInline let count: Int

            @inlinable
            init(_ graph: Graph, requiringIndex: Bool = false) {
                self.graph = graph
                // Families with independent counts can rule out a violation without enumerating vertices.
                let index = !requiringIndex && Graph.self is any IndependentListCounts.Type ? nil : graph.vertexIndex()
                self.index = index
                count = index?.descriptors.count ?? graph.vertexCount
            }

            @inlinable
            func projection(minimumEdges: Int, stoppingAbove limit: Int) -> IndexedGraph<Graph.VertexDescriptor>? where Graph: EdgeListGraph {
                guard !graph.hasRunOut else { return nil }
                if let index {
                    let edges = graph.edges()
                    if minimumEdges > 0, let collection = edges as? any RandomAccessCollection, collection.count < minimumEdges { return nil }
                    return indexed(graph, index: index, edges: edges, stoppingAbove: limit)
                }
                guard graph.edgeCount >= minimumEdges else { return nil }
                return indexed(graph, index: graph.vertexIndex(), edges: graph.edges(), stoppingAbove: limit)
            }
        }

        /// Append each unordered pair once, in encounter order, whichever endpoint comes first.
        @inlinable
        static func connect(_ a: Int, _ b: Int, adjacency: inout [[Int]], seen: inout Set<Int>) {
            guard a != b else { return }
            let key = min(a, b) * adjacency.count + max(a, b)
            guard seen.insert(key).inserted else { return }
            adjacency[a].append(b)
            adjacency[b].append(a)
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
                    !cancellation.hasRunOut,
                    let b = index[destination]
                else { continue }
                connect(a, b, adjacency: &adjacency, seen: &seen)
                if seen.count > edgeLimit { break }
            }

            guard !cancellation.hasRunOut else { return nil }
            return IndexedGraph(vertices: index.descriptors.elements, adjacency: adjacency, edgeCount: seen.count)
        }

        @inlinable
        static func indexed<Graph: IncidenceGraph & VertexListGraph>(
            _ graph: Graph,
            stopAtDensityViolation: Bool = false
        ) -> IndexedGraph<Graph.VertexDescriptor>? where Graph.VertexDescriptor: Hashable {
            let input = Input(graph, requiringIndex: true)
            let limit = stopAtDensityViolation && input.count >= 3 ? maximumEdges(for: input.count) : Int.max
            return projection(input, minimumEdges: 0, stoppingAbove: limit)
        }

        // Reuse the vertex index when counting consumed the only listing.
        @inlinable
        static func projection<Graph>(
            _ input: Input<Graph>,
            minimumEdges: Int,
            stoppingAbove limit: Int
        ) -> IndexedGraph<Graph.VertexDescriptor>? {
            let graph = input.graph
            guard !graph.hasRunOut else { return nil }
            // An edge list keeps its ordering and cheap count checks through a generic caller.
            if let listed = input as? any PlanarEdgeListing {
                return listed.projection(minimumEdges: minimumEdges, stoppingAbove: limit) as? IndexedGraph<Graph.VertexDescriptor>
            }

            let index = input.index ?? graph.vertexIndex()
            let cancellation = GraphCancellation(Graph.self)
            var adjacency = Array(repeating: [Int](), count: input.count)
            var seen = Set<Int>()
            rows: for (a, vertex) in index.descriptors.enumerated() {
                guard !cancellation.hasRunOut else { return nil }
                for edge in cancellation.elements(graph.outgoingEdges(of: vertex)) {
                    guard let end = graph.destination(of: edge), !cancellation.hasRunOut, let b = index[end] else { continue }
                    connect(a, b, adjacency: &adjacency, seen: &seen)
                    if seen.count > limit { break rows }
                }
            }
            guard !cancellation.hasRunOut else { return nil }
            return IndexedGraph(vertices: index.descriptors.elements, adjacency: adjacency, edgeCount: seen.count)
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
            // Lazy graph families can report counts without materializing the vertices.
            // If the bound exceeds Int.max, every representable edge count fits.
            let (limit, overflow) = (vertices - 2).multipliedReportingOverflow(by: 3)
            return overflow ? .max : limit
        }

        @inlinable
        static func decision<Graph: IncidenceGraph & EdgeListGraph>(
            _ graph: Graph,
            countAllEdgesOnViolation: Bool = false,
            starting: () -> Void = {}
        ) -> Decision where Graph.VertexDescriptor: Hashable {
            guard !graph.hasRunOut else { return .interrupted }
            if let listed = Query(graph) as? any ListedPlanarityQuery {
                return listed.run(countAllEdgesOnViolation: countAllEdgesOnViolation, starting: starting)
            }

            // Only endpoints of non-loop edges matter when no vertex list is available.
            starting()
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return .interrupted }
            var vertices: OrderedSet<Graph.VertexDescriptor> = []
            var adjacency: [[Int]] = []
            var seen: Set<Pair<Int, Int>> = []
            for edge in cancellation.elements(graph.edges()) {
                guard let source = graph.source(of: edge), !cancellation.hasRunOut,
                    let destination = graph.destination(of: edge), !cancellation.hasRunOut, source != destination
                else { continue }
                let a = vertices.append(source).index
                let b = vertices.append(destination).index
                guard seen.insert(Pair(min(a, b), max(a, b))).inserted else { continue }
                // A dense prefix already proves nonplanarity, even if later edges
                // introduce more vertices. An Euler observer needs the final counts.
                if !countAllEdgesOnViolation, vertices.count >= 5, seen.count > maximumEdges(for: vertices.count) {
                    return cancellation.hasRunOut ? .interrupted : .nonplanar
                }
                while adjacency.count < vertices.count { adjacency.append([]) }
                adjacency[a].append(b)
                adjacency[b].append(a)
            }
            guard !cancellation.hasRunOut else { return .interrupted }
            let result = classify(adjacency, edges: seen.count)
            return cancellation.hasRunOut ? .interrupted : result
        }

        @usableFromInline
        static func classify(_ adjacency: [[Int]], edges: Int) -> Decision {
            guard adjacency.count >= 5, edges >= 9 else { return .planar }
            let maximum = maximumEdges(for: adjacency.count)
            if edges > maximum {
                return .densityViolation(vertices: adjacency.count, edges: edges, maximum: maximum)
            }
            guard !adjacency.allSatisfy({ $0.count <= 2 }) else { return .planar }
            return decideEmbeddingExistence(adjacency) ? .planar : .nonplanar
        }

        @usableFromInline
        struct Query<Graph: IncidenceGraph & EdgeListGraph> where Graph.VertexDescriptor: Hashable {
            @usableFromInline let graph: Graph

            @inlinable init(_ graph: Graph) { self.graph = graph }
        }

        @usableFromInline
        static func decideEmbeddingExistence(_ adjacency: [[Int]]) -> Bool {
            LeftRightPlanarity(n: adjacency.count, adj: adjacency).isPlanar()
        }
    }

    // A generic drawing can still use the graph's edge list without casting individual edges.
    @usableFromInline
    protocol PlanarEdgeListing {
        associatedtype Projection
        func projection(minimumEdges: Int, stoppingAbove limit: Int) -> Projection?
    }

    extension PlanarityCore.Input: PlanarEdgeListing where Graph: EdgeListGraph {}

    // Recover a vertex listing even when a generic caller requires only edges.
    // The conditional conformance keeps the descriptors and listings strongly typed.
    @usableFromInline
    protocol ListedPlanarityQuery {
        func run(countAllEdgesOnViolation: Bool, starting: () -> Void) -> PlanarityCore.Decision
    }

    extension PlanarityCore.Query: ListedPlanarityQuery where Graph: VertexListGraph {
        @inlinable
        func run(countAllEdgesOnViolation: Bool, starting: () -> Void) -> PlanarityCore.Decision {
            let input = PlanarityCore.Input(graph)
            guard !graph.hasRunOut else { return .interrupted }
            guard input.count >= 5 else { return .planar }
            starting()
            let limit = countAllEdgesOnViolation ? Int.max : PlanarityCore.maximumEdges(for: input.count)
            guard let simple = input.projection(minimumEdges: 9, stoppingAbove: limit) else {
                return graph.hasRunOut ? .interrupted : .planar
            }
            let result = PlanarityCore.classify(simple.adjacency, edges: simple.edgeCount)
            return graph.hasRunOut ? .interrupted : result
        }
    }
#endif
