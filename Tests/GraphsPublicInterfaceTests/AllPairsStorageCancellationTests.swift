import Graphs
import Testing

struct AllPairsStorageCancellationTests {
    enum Method: CaseIterable, Sendable {
        case repeated
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            case floydWarshall, johnson
        #endif
    }

    private final class Vertex: Hashable {
        var onHash: (() -> Void)?

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
            onHash?()
        }
    }

    // A complete client-supplied row isolates the adapter's own dictionary writes.
    private struct Isolate<G: IncidenceGraph & VertexListGraph>: SingleSourceShortestPathAlgorithm where G.VertexDescriptor == Vertex {
        typealias Graph = G
        typealias Weight = Int
        typealias Event = Never
        let ready: () -> Void

        func shortestPaths(
            from source: Vertex,
            in graph: G,
            observation: AlgorithmObservation<Never>?
        ) -> SingleSourceShortestPaths<Vertex, G.EdgeDescriptor, Int> {
            defer { ready() }
            return .init(source: source, distances: [source: .finite(0)], predecessors: [:], hasNegativeCycle: false)
        }
    }

    private static func run<G: IncidenceGraph & VertexListGraph>(
        _ method: Method,
        in graph: G,
        ready: @escaping () -> Void
    ) -> AllPairsShortestPaths<Vertex, G.EdgeDescriptor, Int> where G.VertexDescriptor == Vertex {
        switch method {
            case .repeated:
                return graph.shortestPathsForAllPairs(using: Isolate<G>(ready: ready).allPairs())
            #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                case .floydWarshall:
                    return graph.shortestPathsForAllPairs(
                        using: .floydWarshall(weight: .uniform(1)).observing { event in
                            if case .intermediateVertexCompleted = event { ready() }
                        }
                    )
                case .johnson:
                    return graph.shortestPathsForAllPairs(
                        using: .johnson(weight: .uniform(1)).observing { event in
                            if case .dijkstraCompleted = event { ready() }
                        }
                    )
            #endif
        }
    }

    @Test(arguments: Method.allCases, [false, true])
    func cancellationWhileStoringTheLastRow(_ method: Method, firstWrite: Bool) async {
        await Task {
            let vertex = Vertex()
            var graph = InlineGraph<Vertex, SimpleEdge<Vertex>>()
            _ = graph.addVertex(vertex)
            // A single isolate has no edge lookups. Locate the last two writes instead
            // of assuming a fixed number of dictionary operations per strategy.
            var hashes = 0
            let full = Self.run(method, in: graph) {
                vertex.onHash = { hashes += 1 }
            }
            vertex.onHash = nil
            #expect(hashes >= 2)
            // Streaming starts with two empty dictionaries. Each first insertion can
            // hash twice while growing, so cancel at the boundary between the writes.
            let predecessorHashes = method == .repeated ? hashes / 2 : 1
            let remaining = firstWrite ? predecessorHashes : 0
            #expect(full.distance(from: vertex, to: vertex) == .finite(0))
            _ = try? graph.withTaskCancellation { view in
                let result = Self.run(method, in: view) {
                    vertex.onHash = {
                        hashes -= 1
                        if hashes == remaining { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                }
                vertex.onHash = nil
                #expect(result.status == .incomplete)
                #expect(result.distances.isEmpty && result.predecessors.isEmpty)
            }
            #expect(Task.isCancelled && hashes == remaining)
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        private struct CancellingEdge: VertexListGraph, IncidenceGraph {
            // Enough vertices to exercise the hashed descriptor index.
            let listed = (0 ..< 128).map { _ in Vertex() }
            var vertexCount: Int { listed.count }
            func vertices() -> [Vertex] { listed }
            func outgoingEdges(of vertex: Vertex) -> [Int] { vertex === listed[0] ? [0] : [] }
            func source(of edge: Int) -> Vertex? { listed[0] }

            func destination(of edge: Int) -> Vertex? {
                withUnsafeCurrentTask { $0?.cancel() }
                return listed[1]
            }
        }

        @Test func floydWarshallStopsBeforeIndexingACancelledDestination() async throws {
            try await Task {
                let graph = CancellingEdge()
                var lateHashes = 0
                graph.listed[1].onHash = {
                    if Task.isCancelled { lateHashes += 1 }
                }
                let view = try graph.withTaskCancellation { $0 }
                let table = view.shortestPathsForAllPairs(using: .floydWarshall(weight: .uniform(1)))
                #expect(Task.isCancelled)
                #expect(table.status == .incomplete)
                #expect(table.distances.isEmpty && table.predecessors.isEmpty)
                #expect(lateHashes == 0)
            }.value
        }
    #endif

    private struct Isolates: VertexListGraph, IncidenceGraph {
        let listed: [Vertex]
        let didFinish: () -> Void
        var vertexCount: Int { listed.count }

        func vertices() -> AnyIterator<Vertex> {
            var iterator = listed.makeIterator()
            return AnyIterator {
                let vertex = iterator.next()
                if vertex == nil { didFinish() }
                return vertex
            }
        }

        func outgoingEdges(of vertex: Vertex) -> [Int] { [] }
        func source(of edge: Int) -> Vertex? { nil }
        func destination(of edge: Int) -> Vertex? { nil }
    }

    @Test func completeCustomRowsDistinguishIsolatesFromUnknownVertices() {
        let a = Vertex()
        let b = Vertex()
        var listings = 0
        let graph = Isolates(listed: [a, b]) { listings += 1 }
        var searches = 0
        let table = graph.shortestPathsForAllPairs(using: Isolate<Isolates> { searches += 1 }.allPairs())

        #expect(table.status == .complete)
        #expect(table.distance(from: a, to: a) == .finite(0))
        #expect(table.distance(from: a, to: b) == .infinite)
        #expect(table.shortestPaths(from: b)?.distance(to: a) == .infinite)
        #expect(table.distance(from: a, to: Vertex()) == nil)
        #expect(table.distance(from: Vertex(), to: b) == nil)
        #expect(listings == 1 && searches == 2)
    }

    @Test(arguments: [false, true])
    func cancellationWhileFillingUnreachableDistances(custom: Bool) async {
        await Task {
            let vertices = [Vertex(), Vertex(), Vertex()]
            var first: Int?
            var lateHashes = 0
            let graph = Isolates(listed: vertices) {
                // Arm only after source enumeration. The second distinct key is missing in the first row.
                for (index, vertex) in vertices.enumerated() {
                    vertex.onHash = {
                        if Task.isCancelled { lateHashes += 1 }
                        if first == nil { first = index }
                        if first != index { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                }
            }
            _ = try? graph.withTaskCancellation { view in
                let table = custom ? Self.run(.repeated, in: view, ready: {}) : view.shortestPathsForAllPairs(using: .bfs().allPairs())
                #expect(table.status == .incomplete)
                #expect(table.distances.isEmpty && table.predecessors.isEmpty)
            }
            #expect(Task.isCancelled && lateHashes == 0)
        }.value
    }
}
