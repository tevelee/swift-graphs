import Graphs
import Testing

struct OrderedGraphTests {
    private struct Order<G: IncidenceGraph>: TopologicalSortAlgorithm where G.VertexDescriptor == Int {
        typealias Graph = G
        typealias Event = Never
        let vertices: [Int]

        func topologicalSort(in graph: G, observation: AlgorithmObservation<Never>?) -> TopologicalSortResult<Int> {
            TopologicalSortResult(sortedVertices: vertices)
        }
    }

    private func order<G: TopologicallyOrderedGraph>(_ graph: G) -> [G.VertexDescriptor] {
        Array(graph.topologicalOrder)
    }

    @Test func validatesTheSuppliedOrder() throws {
        let graph = WeightedGraph<Int, Int>(vertices: [2, 1, 0]) {
            (0, 1, -3)
            (0, 1, 8)
        }
        let dag = try #require(graph.acyclicView(using: Order(vertices: [0, 2, 1])))
        #expect(order(dag) == [0, 2, 1])
        #expect(Array(dag.vertices()) == [2, 1, 0])
        #expect(dag.edges().map { dag[$0] } == [-3, 8])
        #expect(dag.inDegree(of: 1) == 2)
        for invalid in [[0, 1], [1, 0, 2], [0, 0, 1], [0, 1, 3]] {
            #expect(graph.acyclicView(using: Order(vertices: invalid)) == nil)
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test(arguments: [[], [0], [1, 0, 2], [2, 1, 0], [0, 1, 2, 2], [0, 1, 2, 3], [0, 1, 3]])
        func suppliedOrdersCannotScheduleDependentTasksTogether(vertices: [Int]) {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let order = TopologicalSortResult(sortedVertices: vertices)
            #expect(throws: VerificationError.invalidOrder) { try order.verify(in: graph) }
            #expect(order.generationsResult(in: graph) == .invalidOrder)
            #expect(order.generations(in: graph) == nil)
            #expect(graph.topologicalGenerations(using: Order(vertices: vertices)) == nil)
        }

        @Test func invalidOrderIsDistinctFromACycleAndAnEmptySchedule() {
            let graph = InlineGraph(edges: [(0, 0)])
            let order = TopologicalSortResult(sortedVertices: [0])
            #expect(order.generationsResult(in: graph) == .invalidOrder)
            #expect(graph.topologicalSort().generationsResult(in: graph) == .cycle([0]))

            let empty = InlineGraph<Int, SimpleEdge<Int>>(edges: [])
            #expect(TopologicalSortResult<Int>(sortedVertices: []).generationsResult(in: empty) == .generations([]))
            #expect(order.generationsResult(in: empty) == .invalidOrder)
        }
    #endif

    @Test func aCycleWitnessRulesOutReusingAnOtherwiseValidOrder() throws {
        let graph = InlineGraph(edges: [(0, 1)])
        let order = TopologicalSortResult(sortedVertices: [0, 1], cycleVertices: [0])
        #expect(!order.isValid)
        #expect(throws: VerificationError.invalidCycle) { try order.verify(in: graph) }
        #expect(order.acyclicView(in: graph) == nil)

        let valid = TopologicalSortResult(sortedVertices: [0, 1])
        #expect(valid.isValid)
        try valid.verify(in: graph)
        #expect(valid.acyclicView(in: graph)?.topologicalOrder == [0, 1])
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            #expect(order.generations(in: graph) == nil)
            #expect(order.generationsResult(in: graph) == .invalidOrder)
            #expect(valid.generations(in: graph) == [[0], [1]])
        #endif
    }

    @Test func validatesSavedOrderAgainstTheSuppliedGraph() throws {
        let saved = TopologicalSortResult(sortedVertices: [0, 2, 1])
        let graph = WeightedGraph<Int, Int>(vertices: [2, 1, 0]) {
            (0, 1, -3)
            (0, 1, 8)
        }
        let dag = try #require(saved.acyclicView(in: graph))
        #expect(order(dag) == [0, 2, 1])
        #expect(Array(dag.vertices()) == [2, 1, 0])
        #expect(dag.edges().map { dag[$0] } == [-3, 8])
        #expect(order(dag.reversed()) == [1, 2, 0])
        #expect(saved.acyclicView(in: InlineGraph(edges: [(0, 1), (1, 2)])) == nil)
        #expect(TopologicalSortResult(sortedVertices: [0, 2, 1], hasCycle: true).acyclicView(in: graph) == nil)
        for invalid in [[0, 1], [1, 0, 2], [0, 0, 1], [0, 1, 3]] {
            #expect(TopologicalSortResult(sortedVertices: invalid).acyclicView(in: graph) == nil)
        }
    }

    @Test func restrictionAndReversalCompose() throws {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (1, 2, 1)
            (2, 3, 1)
        }
        let dag = try #require(graph.acyclicView(using: Order(vertices: [0, 1, 2, 3])))
        let reversed = dag.filterVertices { $0 != 1 }.reversed()
        #expect(order(reversed) == [3, 2, 0])
        #expect(order(reversed.filterEdges { _ in false }) == [3, 2, 0])
        #expect(Array(reversed.successors(of: 3)) == [2])
        #expect(order(dag.reversed().reversed()) == order(dag))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        private final class Input: IncidenceGraph, VertexListGraph {
            let links = [(0, 1), (0, 1), (1, 2)]
            let vertexCount = 4
            var listings = 0
            var opened: [Int] = []
            var singlePassListing = false
            var lost: Set<Int> = [0, 1, 2]

            func vertices() -> [Int] {
                listings += 1
                return singlePassListing && listings > 1 ? [] : [2, 0, 3, 1]
            }

            func outgoingEdges(of vertex: Int) -> [Int] {
                let repeated = opened.contains(vertex)
                opened.append(vertex)
                return links.indices.filter { links[$0].0 == vertex && !(repeated && lost.contains($0)) }
            }

            func outDegree(of vertex: Int) -> Int { links.filter { $0.0 == vertex }.count }
            func source(of edge: Int) -> Int? { links[edge].0 }
            func destination(of edge: Int) -> Int? { links[edge].1 }
        }

        @Test(arguments: [[0, 1, 2], [1]])
        func validationRejectsLostIncidences(lost: [Int]) {
            func input() -> Input {
                let graph = Input()
                graph.lost = Set(lost)
                return graph
            }
            #expect(input().acyclicView() == nil)
            #expect(input().acyclicView(using: .kahn().prioritizing(by: <)) == nil)
            #expect(input().acyclicView(using: .dfs()) == nil)
            var seen: [Int] = []
            #expect(input().acyclicView(using: .dfs().observing(.edgeExamined) { seen.append($0) }) == nil)
            #expect(seen.sorted() == [0, 1, 2])
        }

        @Test func savedOrderChecksEachOutgoingRowOnce() throws {
            let graph = Input()
            graph.lost = []
            let saved = TopologicalSortResult(sortedVertices: [0, 1, 2, 3])
            let dag = try #require(saved.acyclicView(in: graph))
            #expect(dag.topologicalOrder == saved.sortedVertices)
            #expect(graph.listings == 1)
            #expect(graph.opened == [2, 0, 3, 1])
        }

        @Test func aSnapshotKeepsSinglePassDependenciesForValidationAndQueries() throws {
            let graph = Input()
            graph.singlePassListing = true
            let dag = try #require(graph.snapshot().acyclicView())
            #expect(Array(dag.vertices()) == [2, 0, 3, 1])
            #expect(Array(dag.outgoingEdges(of: 0)) == [0, 1])
            #expect(dag.pathCounts(from: 0) == [0: 1, 1: 2, 2: 2, 3: 0])
            #expect(dag.shortestDistances(from: 0, using: .dag(weight: .uniform(1))) == [0: 0, 1: 1, 2: 2])
            #expect(graph.listings == 1)
            #expect(graph.opened == [2, 0, 3, 1])
        }

        private struct SavedOrder<G: IncidenceGraph>: TopologicalSortAlgorithm where G.VertexDescriptor == Int {
            typealias Graph = G
            typealias Event = Never
            let result: TopologicalSortResult<Int>

            func topologicalSort(in graph: G, observation: AlgorithmObservation<Never>?) -> TopologicalSortResult<Int> {
                result
            }
        }

        @Test func standaloneOrderCanVerifyAnotherGraphWithFewerEdges() throws {
            let graph = Input()
            graph.lost = []
            let result = graph.topologicalSort(using: .kahn())
            let other = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3]) { (0, 2, 1) }
            try result.verify(in: other)
            #expect(result.acyclicView(in: other)?.topologicalOrder == result.sortedVertices)
            let order = SavedOrder<WeightedGraph<Int, Int>>(result: result)
            #expect(other.acyclicView(using: order)?.topologicalOrder == result.sortedVertices)
        }

        @Test func diagnosesCyclesAndRetainsIsolates() throws {
            let empty = WeightedGraph<Int, Int>()
            #expect(empty.acyclicView()?.topologicalOrder.isEmpty == true)
            let cycle = InlineGraph(edges: [(0, 1), (1, 0)])
            #expect(cycle.acyclicView() == nil)
            #expect(InlineGraph(edges: [(0, 0)]).acyclicView() == nil)
            let graph = WeightedGraph<Int, Int>(vertices: [2]) { (0, 1, 1) }
            var visits = 0
            let result = graph.acyclicView(using: .kahn().observing(.vertexDiscovered) { _ in visits += 1 })
            let dag = try #require(result)
            #expect(order(dag.reversed()) == Array(order(dag).reversed()))
            #expect(Set(dag.topologicalOrder) == [0, 1, 2])
            #expect(visits == 3)
        }
    #endif
}

extension OrderedGraphTests {
    @MainActor
    @Test(arguments: [false, true])
    func validatedViewsKeepTheInterruptedIncomingRow(acyclic: Bool) async throws {
        let input = FilteredInputTests.SinglePass()
        var interrupt = false
        let graph = try input.withTaskCancellation { base in
            base.filterEdges { edge in
                if interrupt && edge == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return edge == 0 || edge == 1
            }
        }
        @MainActor func exercise<G: BidirectionalGraph>(_ view: G) async
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let cache = view.memoized(capacity: 1)
            let reads = input.reads
            interrupt = true
            await Task { @MainActor in
                #expect(cache.incomingEdges(of: 1).isEmpty)
                #expect(Task.isCancelled)
            }.value
            interrupt = false
            #expect(cache.incomingEdges(of: 1) == [0, 1])
            #expect(input.reads == reads + 1)
        }

        if acyclic {
            let dag = try #require(graph.acyclicView(using: Order(vertices: [0, 1])))
            await exercise(dag)
        } else {
            let bipartite = try #require(graph.bipartiteView(partition: { $0 == 0 ? .left : .right }))
            await exercise(bipartite)
        }
    }
}
