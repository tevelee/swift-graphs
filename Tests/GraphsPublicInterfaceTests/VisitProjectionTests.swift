import Graphs
import Testing

struct VisitProjectionTests {
    @Test(arguments: Projection.allCases)
    func validChainsReadEachPredecessorOnce(projection: Projection) {
        let input = Chain()
        let snapshot = Snapshot()
        snapshot.incoming = [3: 3, 2: 2, 1: 1]
        #expect(projection.read(snapshot, in: input) == (projection == .edges ? [1, 2, 3] : [0, 1, 2, 3]))
        #expect(snapshot.reads <= 4)
        #expect(input.sources == [3, 2, 1])
    }

    @Test func aNilVertexIsStillPartOfTheRoute() throws {
        let graph = InlineGraph<Int?, SimpleEdge<Int?>>(edges: [(nil, 1)])
        let visit = try #require(graph.search(from: nil, using: .bfs()).first { $0.currentVertex == 1 })
        #expect(visit.vertices(in: graph) == [nil, 1])
        #expect(visit.edges(in: graph) == [SimpleEdge(source: nil, destination: 1)])
        #expect(visit.path(in: graph)?.vertices == [nil, 1])
    }

    @Test func customVisitsDoNotRequireVertexEquality() {
        struct Visit: SearchTreeVisit, IncidenceGraph {
            struct Vertex { let id: Int }
            typealias Edge = Int
            typealias VertexDescriptor = Vertex
            typealias EdgeDescriptor = Edge
            let source = Vertex(id: 0)
            let currentVertex = Vertex(id: 1)
            func hasPath(to vertex: Vertex) -> Bool { vertex.id == 0 || vertex.id == 1 }
            func predecessorEdge(of vertex: Vertex) -> Edge? { vertex.id == 1 ? 1 : nil }
            func predecessor(of vertex: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> Vertex? {
                predecessorEdge(of: vertex).flatMap(graph.source)
            }
            func outgoingEdges(of vertex: Vertex) -> [Int] { vertex.id == 0 ? [1] : [] }
            func source(of edge: Int) -> Vertex? { source }
            func destination(of edge: Int) -> Vertex? { currentVertex }
        }
        let visit = Visit()
        #expect(visit.vertices(in: visit).map(\.id) == [0, 1])
        #expect(visit.edges(in: visit) == [1])
        #expect(visit.path(in: visit)?.vertices.map(\.id) == [0, 1])
    }

    // Bound a bad walk independently so a regression reports a failure
    // instead of hanging the test process.
    private final class Snapshot: SearchTreeVisit {
        typealias Vertex = Int
        typealias Edge = Int
        var onRead: (String) -> Void = { _ in }
        var source: Int {
            onRead("source")
            return 0
        }
        var currentVertex: Int {
            onRead("current")
            return 3
        }
        var reads = 0
        let limit = 32
        var incoming: [Int: Int] = [:]
        func hasPath(to vertex: Int) -> Bool { vertex == source || incoming[vertex] != nil }
        func predecessorEdge(of vertex: Int) -> Int? {
            reads += 1
            return reads <= limit ? incoming[vertex] : nil
        }
        func predecessor(of vertex: Int, in graph: some IncidenceGraph<Int, Int>) -> Int? {
            predecessorEdge(of: vertex).flatMap(graph.source)
        }
    }

    @Test(arguments: Projection.allCases, 0 ... 3)
    func projectionReadsEachEndpointOnceAndStopsAtCancellation(projection: Projection, stop: Int) async throws {
        try await Task {
            let input = Chain()
            let graph = try input.withTaskCancellation { $0 }
            let snapshot = Snapshot()
            snapshot.incoming = [3: 3, 2: 2, 1: 1]
            var reads: [String] = []
            snapshot.onRead = { field in
                reads.append(field)
                if reads.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
            }
            if stop == 0 { withUnsafeCurrentTask { $0?.cancel() } }
            let result = projection.read(snapshot, in: graph)
            #expect(reads == Array(["source", "current"].prefix(stop)))
            if stop < 3 {
                #expect(result.isEmpty)
                #expect(snapshot.reads == 0)
                #expect(input.sources.isEmpty)
            } else {
                #expect(result == (projection == .edges ? [1, 2, 3] : [0, 1, 2, 3]))
                #expect(input.sources == [3, 2, 1])
            }
        }.value
    }

    @Test(arguments: Projection.allCases)
    func malformedChainsNeverProducePartialRoutes(projection: Projection) {
        let input = Chain()
        let snapshot = Snapshot()
        for parents in [[3: 2], [3: 3, 2: 2], [3: 3, 2: 2, 1: 1]] {
            snapshot.incoming = parents
            snapshot.reads = 0
            input.parents = parents[3] == 2 ? [2: 0] : [3: 2, 2: 1, 1: 2]
            #expect(projection.read(snapshot, in: input).isEmpty)
            #expect(snapshot.reads < snapshot.limit)
        }
        snapshot.incoming = [3: 3, 2: 2, 1: 1]
        snapshot.reads = 0
        input.parents = [3: 2]
        #expect(projection.read(snapshot, in: input).isEmpty)
    }

    @Test func undiscoveredVerticesHaveNoProjectedRoute() throws {
        let input = Chain()
        let bfs = try #require(input.search(from: 0, using: .bfs()).first { $0.currentVertex == 1 })
        let dfs = try #require(input.search(from: 0, using: .dfs()).first { $0.currentVertex == 1 })
        #expect(bfs.vertices(to: 0, in: input) == [0])
        #expect(dfs.vertices(to: 0, in: input) == [0])
        #expect(bfs.vertices(to: 99, in: input).isEmpty)
        #expect(dfs.vertices(to: 99, in: input).isEmpty)
        #expect(bfs.path(to: 0, in: input)?.vertices == [0])
        #expect(dfs.path(to: 0, in: input)?.vertices == [0])
        #expect(bfs.path(to: 99, in: input) == nil)
        #expect(dfs.path(to: 99, in: input) == nil)
    }

    final class Chain: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var sources: [Int] = []
        var stop: Int?

        var shortcut = false
        var parents: [Int: Int]?
        func outgoingEdges(of vertex: Int) -> [Int] {
            if shortcut && vertex == 0 { return [1, 4] }
            return vertex < 3 ? [vertex + 1] : []
        }
        func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).count }
        func source(of edge: Int) -> Int? {
            sources.append(edge)
            if let parents { return parents[edge] }
            if edge == stop { withUnsafeCurrentTask { $0?.cancel() } }
            return edge == 4 ? 0 : edge - 1
        }
        func destination(of edge: Int) -> Int? { edge == 4 ? 3 : edge }
    }

    enum Projection: CaseIterable {
        case vertices, edges, path

        func read(_ visit: some SearchTreeVisit<Int, Int>, in graph: some IncidenceGraph<Int, Int>) -> [Int] {
            switch self {
                case .vertices: visit.vertices(in: graph)
                case .edges: visit.edges(in: graph)
                case .path: visit.path(in: graph)?.vertices ?? []
            }
        }
    }

    @Test func interruptedParentLookupReturnsNil() async throws {
        func check(_ find: @escaping @Sendable (Chain) throws -> any SearchTreeVisit<Int, Int>) async throws {
            try await Task {
                let input = Chain()
                let visit = try find(input)
                input.sources = []
                input.stop = 3
                let graph = try input.withTaskCancellation { $0 }
                #expect(visit.predecessor(of: 3, in: graph) == nil)
                #expect(visit.predecessor(in: graph) == nil)
                #expect(input.sources == [3])
                #expect(visit.predecessor(in: input) == 2)
            }.value
        }

        try await check { input in
            let visit = try #require(input.search(from: 0, using: .bfs()).first { $0.currentVertex == 3 })
            return visit
        }
        try await check { input in
            let visit = try #require(input.search(from: 0, using: .dfs()).first { $0.currentVertex == 3 })
            return visit
        }
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            try await check { input in
                let visit = try #require(input.search(from: 0, using: .dijkstra(weight: .uniform(UInt(1)))).first { $0.currentVertex == 3 })
                return visit
            }
        #endif
    }

    @Test func interruptedIncomingEdgeSkipsTheEndpointLookup() async throws {
        struct Visit: ShortestPathResult {
            let source = 0
            func distance(to vertex: Int) -> Cost<Int> { .finite(vertex) }
            func predecessorEdge(of vertex: Int) -> Int? {
                withUnsafeCurrentTask { $0?.cancel() }
                return vertex
            }
        }

        try await Task {
            let input = Chain()
            let graph = try input.withTaskCancellation { $0 }
            #expect(Visit().predecessor(of: 3, in: graph) == nil)
            #expect(input.sources.isEmpty)
        }.value
    }

    @Test func interruptedCurrentVertexSkipsTheParentLookup() async throws {
        try await Task {
            let input = Chain()
            let graph = try input.withTaskCancellation { $0 }
            let visit = Snapshot()
            visit.incoming = [3: 3]
            visit.onRead = { _ in withUnsafeCurrentTask { $0?.cancel() } }
            #expect(visit.predecessor(in: graph) == nil)
            #expect(visit.reads == 0 && input.sources.isEmpty)
        }.value
    }

    @Test(arguments: Projection.allCases, [0, 3, 1])
    func cancellingAParentLookupDiscardsTheWholeProjection(projection: Projection, stop: Int) async throws {
        try await Task {
            let input = Chain()
            let visit = try #require(input.search(from: 0, using: .bfs()).first { $0.currentVertex == 3 })
            input.sources = []
            input.stop = stop
            let completed = try? input.withTaskCancellation { graph in
                if stop == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                #expect(projection.read(visit, in: graph).isEmpty)
                #expect(visit.vertices(to: 3, in: graph).isEmpty)
                #expect(visit.edges(to: 3, in: graph).isEmpty)
                #expect(visit.path(to: 3, in: graph) == nil)
                return true
            }
            #expect(completed == nil)
            #expect(input.sources == (stop == 0 ? [] : Array((stop ... 3).reversed())))
            #expect(projection.read(visit, in: input) == (projection == .edges ? [1, 2, 3] : [0, 1, 2, 3]))
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func cancellingTheSpurSearchDiscardsItsRoute() async {
            await Task {
                let input = Chain()
                input.shortcut = true
                let completed = try? input.withTaskCancellation { graph in
                    var alternative = false
                    let cost = CostDefinition<CancellableGraphView<Chain>, UInt> { edge, _ in
                        // The last edge of the alternative is the last one that the search prices.
                        if alternative && edge == 3 {
                            input.sources = []
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                        return 1
                    }
                    let paths = graph.allPaths(from: 0, to: 3, using: .yen(weight: cost))
                        .observing { if case .candidateAdded = $0 { Issue.record("Interrupted spur announced as a candidate") } }
                    let iterator = paths.makeIterator()
                    #expect(iterator.next()?.edges == [4])
                    alternative = true
                    #expect(iterator.next() == nil)
                    // The search already knows the vertices of its route.
                    #expect(input.sources.isEmpty)
                    return true
                }
                #expect(completed == nil)
            }.value
        }
    #endif
}
