import Graphs
import Testing

@MainActor
struct FlowFieldLookupTests {
    private final class Chain: BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        var rows: [Int] = []
        var steps: [Int] = []
        var interrupt = false

        func outgoingEdges(of vertex: Int) -> [Int] { (0 ..< 4).contains(vertex) ? [vertex] : [] }
        func incomingEdges(of vertex: Int) -> [Int] {
            rows.append(vertex)
            return (1 ... 4).contains(vertex) ? [vertex - 1] : []
        }
        func source(of edge: Int) -> Int? { edge }
        func destination(of edge: Int) -> Int? {
            steps.append(edge)
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            return edge + 1
        }
    }

    @Test func defaultFieldFollowsForwardEdgesToTheNearestExit() {
        let roads = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 1)
            (0, 3, 20)
            (2, 4, 1)
        }
        let field = roads.flowField(toward: AnyIterator([2, 3].makeIterator()))
        #expect(field.destination(from: 0) == 3)
        #expect(field.path(from: 0)?.vertices == [0, 3])
        #expect(field.distance(from: 0) == 1)
        #expect(field.nextStep(from: 1) == 2)
        #expect(field.distance(from: 4) == nil)
        #expect(roads.flowField(toward: []).distance(from: 0) == nil)
    }

    @Test func groupingByDistanceSharesTheReverseSearch() {
        let graph = Chain()
        let field = graph.flowField(toward: [4])
        #expect(graph.rows.isEmpty)
        #expect([4, 2, 2].grouped(by: field) == [0: [4], 2: [2, 2]])
        let prefix = graph.rows
        #expect(!prefix.contains(0))
        #expect(field.path(from: 2)?.vertices == [2, 3, 4])
        #expect(field[2] == field.distance(from: 2))
        #expect(graph.rows == prefix)
        #expect([1, 0, 5].map(field) == [3, 4, nil])
        #expect(graph.rows == [4, 3, 2, 1, 0])
    }

    @Test func aTemporaryMissDuringObservationIsRetried() {
        var inspect: (() -> Void)?
        let field = Chain().flowField(
            toward: [4],
            using: .bfs().observing(.vertexExamined) { vertex in
                if vertex == 3 { inspect?() }
            }
        )
        var nested: [Int] = []
        let distances = field.mapValues { $0 ?? -1 }.memoized()
        inspect = { [weak distances] in
            if let distances { nested.append(distances[0]) }
        }
        #expect(field[2] == 2)
        #expect(nested == [-1])
        #expect(distances[0] == 4)
    }

    @Test func pathsReuseTheReverseSearchAfterInterruptedReconstruction() async throws {
        let graph = Chain()
        let field = try graph.withTaskCancellation { $0.flowField(toward: [4], using: .bfs()) }
        #expect(field.distance(from: 2) == 2)
        let prefix = graph.rows
        graph.interrupt = true
        await Task { @MainActor in
            #expect(field.path(from: 2) == nil)
            #expect(Task.isCancelled)
        }.value
        #expect(graph.steps == [2])

        graph.interrupt = false
        let route = try #require(field.path(from: 2))
        #expect(route.source == 2)
        #expect(route.destination == 4)
        #expect(route.vertices == [2, 3, 4])
        #expect(route.edges == [2, 3])
        #expect(graph.rows == prefix)
        #expect(field.path(from: 0)?.edges == [0, 1, 2, 3])
        #expect(graph.rows == [4, 3, 2, 1, 0])
    }

    @Test(arguments: [false, true], [false, true])
    func cancellingAnEndpointPreservesTheSettledPrefix(cancellable: Bool, cached: Bool) async throws {
        let graph = Chain()

        func check<Search: SettledSearch>(_ field: FlowField<Search>) async
        where Search.Element.Vertex == Int, Search.Element.Edge == Int, Search.Element.SettledDistance: FixedWidthInteger {
            graph.rows = []
            graph.steps = []
            if cached { #expect(field.distance(from: 2) == 2) }
            graph.interrupt = true
            await Task { @MainActor in
                let step = field.nextStep(from: 2)
                #expect(Task.isCancelled)
                #expect(step == (cancellable ? nil : 3))
                if cancellable {
                    #expect(field.nextEdge(from: 2) == nil)
                    #expect(field.nextStep(from: 2) == nil)
                    #expect(field.distance(from: 0) == nil)
                    #expect(field[2] == nil)
                    #expect(field.destination(from: 2) == nil)
                }
            }.value
            graph.interrupt = false
            #expect(graph.steps == [2])
            let prefix = graph.rows
            #expect(field.nextEdge(from: 2) == 2)
            #expect(graph.steps == [2])
            #expect(field.distance(from: 2) == 2)
            #expect(field[2] == 2)
            #expect(field.destination(from: 2) == 4)
            #expect(field.nextStep(from: 2) == 3)
            #expect(graph.rows == prefix)
            #expect(field.nextStep(from: 0) == 1)
            #expect(field.distance(from: 0) == 4)
            // Exhaust the search before counting rows. A strategy may defer expanding vertex zero.
            #expect(field.nextStep(from: 5) == nil)
            #expect(graph.rows == [4, 3, 2, 1, 0])
            #expect(graph.steps == [2, 2, 0])
        }

        func run<G: BidirectionalGraph>(_ input: G) async where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            await check(input.flowField(toward: [4], using: .bfs()))
            #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                await check(input.flowField(toward: [4], using: .dijkstra(weight: .uniform(UInt(1)))))
                await check(input.flowField(toward: [4], using: .uniformCostSearch(weight: .uniform(UInt(1)))))
                await check(input.flowField(toward: [4], using: .dial(maximumEdgeWeight: 1, weight: .uniform(1))))
                await check(input.flowField(toward: [4], using: .zeroOneBFS(weight: .uniform(1))))
            #endif
        }

        if cancellable {
            try await run(graph.withTaskCancellation { $0 })
        } else {
            await run(graph)
        }
    }
}
