import Graphs
import Testing

struct ConnectedInputTests {
    private final class Input: IncidenceGraph, VertexListGraph {
        let edges: [(Int, Int)]
        var vertexCount: Int { 3 }
        var listings = 0
        var opened: [Int] = []

        init(_ edges: [(Int, Int)]) { self.edges = edges }

        func vertices() -> AnyIterator<Int> {
            listings += 1
            return AnyIterator((0 ..< (listings == 1 ? vertexCount : 0)).makeIterator())
        }

        func outgoingEdges(of v: Int) -> AnyIterator<Int> {
            let repeated = opened.contains(v)
            opened.append(v)
            return AnyIterator(edges.indices.filter { !repeated && edges[$0].0 == v }.makeIterator())
        }

        func source(of edge: Int) -> Int? { edges[edge].0 }
        func destination(of edge: Int) -> Int? { edges[edge].1 }
        func outDegree(of v: Int) -> Int { edges.filter { $0.0 == v }.count }
    }

    @Test func weakTraversalCanChangeDirectionAfterReachingASink() {
        let edges = [(1, 0), (1, 2)]
        let graph = Input(edges)
        #expect(graph.isConnected())
        #expect(graph.listings == 1)
        #expect(graph.opened.sorted() == [0, 1, 2])

        let rooted = Input(edges)
        #expect(!rooted.isConnected(using: .bfs().startingAt(0)))
        #expect(rooted.listings == 0)
        #expect(rooted.opened == [0])
        #expect(Input(edges).isConnected(using: .dfs().startingAt(1)))
    }

    @Test func rootedQueriesFollowOnlyOutgoingEdges() {
        let edges = [(0, 1), (2, 1)]
        #expect(Input(edges).isConnected())
        let fork = Input(edges)
        #expect(!fork.canReachAll(from: 0))
        #expect(fork.listings == 0)
        #expect(fork.opened == [0, 1])
        let reversed = edges.map { ($0.1, $0.0) }
        #expect(Input(reversed).canReachAll(from: 1, using: .dfs()))
        #expect(!Input(reversed).canReachAll(from: 1, using: RootOnly()))
        #expect(!Input(reversed).canReachAll(from: 1, using: .bfs().stoppingAfterExpanding(1)))
        #expect(!Input(reversed).canReachAll(from: 1, using: .bfs().excluding([0])))
        #expect(!Input([(0, 1)]).canReachAll(from: 0))
        let single = InlineGraph<Int, SimpleEdge<Int>>(vertices: [0], edges: [])
        #expect(single.canReachAll(from: 0))
        #expect(InlineGraph<Int, SimpleEdge<Int>>().isConnected())
    }

    @Test func aSingleVertexStillRequiresAVisitFromTheSuppliedTraversal() {
        typealias Network = InlineGraph<Int, SimpleEdge<Int>>
        let graph = Network(vertices: [0], edges: [])
        let stopped = BreadthFirstSearch<Network>().stoppingAfterExpanding(0)
        #expect(graph.reachableVertices(from: 0, using: stopped).isEmpty)
        #expect(!graph.canReachAll(from: 0, using: stopped))
        #expect(!graph.isConnected(using: .traversing(using: stopped, startingVertex: 0)))
        #expect(graph.canReachAll(from: 0, using: .bfs().stoppingAfterExpanding(1)))
        #expect(graph.isConnected())
    }

    @Test func aSingleVertexStillNotifiesRootedObservers() {
        typealias Network = InlineGraph<Int, SimpleEdge<Int>>
        let graph = Network(vertices: [0], edges: [])
        var examined: [Int] = []
        let bfs = BreadthFirstSearch<Network>().observing(.vertexExamined) { examined.append($0) }
        #expect(graph.canReachAll(from: 0, using: bfs))
        #expect(examined == [0])

        var events = 0
        #expect(graph.isConnected(using: .bfs().startingAt(0).observing { _ in events += 1 }))
        #expect(events > 0)
    }

    @Test func rootedQueriesKeepObserversAndConsumeEachRowOnce() {
        let graph = Input([(0, 2), (0, 1), (0, 2), (1, 0)])
        var examined: [Int] = []
        let bfs = BreadthFirstSearch<Input>().observing { event in
            if case .edgeExamined(let edge) = event { examined.append(edge) }
        }
        #expect(graph.canReachAll(from: 0, using: bfs))
        #expect(examined == [0, 1, 2, 3])
        #expect(graph.opened == [0, 2, 1])
    }

    private struct RootOnly: TraversalAlgorithm {
        typealias Graph = Input
        typealias Event = Never

        func traverse(from source: Int, in graph: Input, observation: AlgorithmObservation<Never>?) -> TraversalResult<Int, Int> {
            .init(vertices: [source], edges: [])
        }
    }

    @Test func aCustomTraversalMayLeaveTheFirstRowUnexpanded() {
        let edges = [(0, 1), (0, 2)]
        #expect(Input(edges).isConnected(using: .traversing(using: RootOnly())))
        #expect(!Input(edges).isConnected(using: .traversing(using: RootOnly(), startingVertex: 0)))
    }

    @Test func weakConnectivityCanStartWithNoTraversalVisits() {
        let stopped = BreadthFirstSearch<Input>().stoppingAfterExpanding(0)
        let edges = [(0, 1), (2, 1)]
        let graph = Input(edges)
        #expect(graph.isConnected(using: .traversing(using: stopped)))
        #expect(graph.listings == 1)
        #expect(graph.opened.sorted() == [0, 1, 2])
        #expect(!Input([(0, 1)]).isConnected(using: .traversing(using: stopped)))
        #expect(!Input(edges).canReachAll(from: 0, using: stopped))
    }

    private final class Probe: Hashable {
        var cancel = false
        var hashes = 0

        static func == (lhs: Probe, rhs: Probe) -> Bool { lhs === rhs }

        func hash(into hasher: inout Hasher) {
            hashes += 1
            if cancel { withUnsafeCurrentTask { $0?.cancel() } }
            hasher.combine(ObjectIdentifier(self))
        }
    }

    private typealias Network = InlineGraph<Probe, SimpleEdge<Probe>>

    private struct Recorded: TraversalAlgorithm {
        typealias Graph = CancellableGraphView<Network>
        typealias Event = Never

        let visits: [Probe]
        let interrupt: Bool

        func traverse(from source: Probe, in graph: Graph, observation: AlgorithmObservation<Never>?) -> TraversalResult<Probe, SimpleEdge<Probe>> {
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            return .init(vertices: visits, edges: [])
        }
    }

    @Test(arguments: [false, true])
    func interruptedRootedTraversalCannotReportConnectivity(duringHash: Bool) async {
        await Task {
            let jobs = (0 ..< 16).map { _ in Probe() }
            let graph = Network(vertices: jobs) { _ in [] }
            let recorded = Recorded(visits: jobs, interrupt: !duringHash)
            for job in jobs {
                job.hashes = 0
                job.cancel = duringHash
            }
            let result = try? graph.withTaskCancellation { view in
                let connected = view.canReachAll(from: jobs[0], using: recorded)
                #expect(!connected)
                return connected
            }
            #expect(result == nil)
            let hashes = jobs.reduce(0) { $0 + $1.hashes }
            #expect(hashes == (duringHash ? 1 : 0))
        }.value
    }

    @Test func repeatedVisitsDoNotProveConnectivity() throws {
        let jobs = (0 ..< 3).map { _ in Probe() }
        let graph = Network(vertices: jobs) { _ in [] }
        let recorded = Recorded(visits: [jobs[0], jobs[0], jobs[1]], interrupt: false)
        try graph.withTaskCancellation { view in
            #expect(!view.isConnected(using: .traversing(using: recorded, startingVertex: jobs[0])))
            #expect(!view.canReachAll(from: jobs[0], using: recorded))
        }
    }

    @Test func breadthFirstConnectivityKeepsRowOrderAndObservation() {
        let edges = [(0, 2), (0, 1), (0, 2), (1, 0)]
        let observed = Input(edges)
        var examined: [Int] = []
        let strategy = TraversalBasedConnectedProperty<Input, BreadthFirstSearch<Input>>.bfs().observing { event in
            if case .edgeExamined(let edge) = event { examined.append(edge) }
        }
        #expect(observed.isConnected(using: strategy))
        #expect(examined == [0, 1, 2, 3])
        let plain = Input(edges)
        #expect(plain.isConnected(using: .bfs()))
        #expect(plain.opened == [0, 2, 1])
        #expect(plain.opened == observed.opened)
    }

    @Test func rootedBreadthFirstConnectivityNeedsOnlyDistanceScanHashing() {
        let jobs = (0 ..< 128).map { _ in Probe() }
        let graph = Network(vertices: jobs) { job in job === jobs[0] ? Array(jobs.dropFirst()) : [] }
        for job in jobs { job.hashes = 0 }
        let distances = graph.shortestDistances(from: jobs[0])
        let scan = jobs.reduce(0) { $0 + $1.hashes }
        #expect(distances.count == jobs.count)
        for job in jobs { job.hashes = 0 }
        let connected = graph.canReachAll(from: jobs[0], using: .bfs())
        let hashes = jobs.reduce(0) { $0 + $1.hashes }
        #expect(connected)
        #expect(hashes <= scan)
    }

    @Test(arguments: [true, false])
    func weakConnectivityMatchesAllThreeVertexCuts(filtered: Bool) {
        for mask in 0 ..< 512 {
            let edges = (0 ..< 9).compactMap { mask & (1 << $0) == 0 ? nil : ($0 / 3, $0 % 3) }
            // On three vertices every nontrivial cut isolates a singleton.
            let connected = (0 ..< 3).allSatisfy { v in edges.contains { ($0.0 == v) != ($0.1 == v) } }
            for dfs in [true, false] {
                let graph = Input(edges)
                let actual: Bool
                if filtered {
                    let view = graph.filterVertices { _ in true }
                    actual = dfs ? view.isConnected(using: .dfs()) : view.isConnected(using: .bfs())
                } else {
                    actual = dfs ? graph.isConnected(using: .dfs()) : graph.isConnected(using: .bfs())
                }
                guard actual == connected, graph.listings == 1, graph.opened.sorted() == [0, 1, 2] else {
                    Issue.record("Edges \\(edges), DFS \\(dfs), expected \\(connected), got \\(actual), rows \\(graph.opened)")
                    return
                }
            }
        }
    }
}
