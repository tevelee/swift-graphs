import Graphs
import Testing

struct SinglePassCycleTests {
    private final class Input: IncidenceGraph, VertexListGraph, EdgeListGraph {
        let arcs: [(Int, Int)]
        let vertexCount = 3
        var edgeCount: Int { arcs.count }
        var listings = 0
        var scans = 0
        var rows: [Int] = []
        var requested: [Int] = []
        var resolved: [Int] = []

        var step = 0
        var stop: Int?

        func checkpoint() {
            if step == stop { withUnsafeCurrentTask { $0?.cancel() } }
            step += 1
        }

        func listing(_ values: [Int]) -> AnyIterator<Int> {
            checkpoint()
            var iterator = values.makeIterator()
            return AnyIterator {
                self.checkpoint()
                return iterator.next()
            }
        }

        init(_ arcs: [(Int, Int)]) { self.arcs = arcs }

        func vertices() -> AnyIterator<Int> {
            listings += 1
            return listing(listings == 1 ? [0, 1, 2] : [])
        }

        func edges() -> AnyIterator<Int> {
            scans += 1
            return listing(scans == 1 ? Array(arcs.indices) : [])
        }

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            let repeated = rows.contains(vertex)
            rows.append(vertex)
            let edges = listing(arcs.indices.filter { !repeated && arcs[$0].0 == vertex })
            return AnyIterator {
                guard let edge = edges.next() else { return nil }
                self.requested.append(edge)
                return edge
            }
        }

        func outDegree(of vertex: Int) -> Int { arcs.filter { $0.0 == vertex }.count }
        func source(of edge: Int) -> Int? {
            checkpoint()
            return arcs[edge].0
        }

        func destination(of edge: Int) -> Int? {
            checkpoint()
            resolved.append(edge)
            return arcs[edge].1
        }
    }

    private struct Rows: IncidenceGraph, VertexListGraph {
        let input: Input
        var vertexCount: Int { input.vertexCount }
        func outDegree(of vertex: Int) -> Int { input.outDegree(of: vertex) }
        func vertices() -> AnyIterator<Int> { input.vertices() }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> { input.outgoingEdges(of: vertex) }
        func source(of edge: Int) -> Int? { input.source(of: edge) }
        func destination(of edge: Int) -> Int? { input.destination(of: edge) }
    }

    @Test func unionFindConfirmsDirectionWithoutReopeningRows() {
        let input = Input([(0, 1), (0, 1), (1, 0), (1, 2), (2, 0)])
        checkConfirmation(Rows(input: input), closing: 2)
        #expect(input.listings == 1)
        #expect(input.scans == 0)
        #expect(input.rows == [0, 1])
        #expect(input.requested == [0, 1, 2])
    }

    private struct Links: UndirectedIncidenceGraph, VertexListGraph {
        let copies: Int
        func vertices() -> [Int] { [0, 0, 1] }
        func outgoingEdges(of vertex: Int) -> [Int] { Array(repeating: vertex, count: copies) }
        func source(of edge: Int) -> Int? { edge }
        func destination(of edge: Int) -> Int? { 1 - edge }
        func edgeIdentity(of edge: Int) -> Int { 0 }
    }

    @Test func unionFindCountsLinksOnceAndKeepsEqualParallelCopies() {
        for copies in 1 ... 2 {
            let graph = Links(copies: copies)
            var seen: [Int] = []
            let check = UnionFindCyclicProperty<Links>().observing(.edgeExamined) { seen.append($0) }
            #expect(graph.isCyclic(using: check) == (copies == 2))
            #expect(seen.count == copies)
        }
    }

    @Test func cancellingTheRowScanStopsAtEachReadAndEvent() async {
        func run(_ input: Input) -> Bool? {
            try? Rows(input: input).withTaskCancellation { graph in
                let cycle = graph.isCyclic(using: .unionFind().observing { _ in input.checkpoint() })
                if Task.isCancelled { #expect(!cycle) }
                return cycle
            }
        }

        let arcs = [(0, 1), (0, 1), (1, 0)]
        let control = Input(arcs)
        #expect(run(control) == true)
        for stop in 0 ..< control.step {
            await Task {
                let input = Input(arcs)
                input.stop = stop
                #expect(run(input) == nil)
                #expect(input.step == stop + 1)
            }.value
        }
    }

    @Test func unobservedDFSStopsAtTheFirstClosingEdge() {
        let graph = Input([(0, 1), (0, 2), (1, 0), (1, 2), (2, 0)])
        #expect(graph.isCyclic())
        #expect(graph.rows == [0, 1])
        #expect(graph.requested == [0, 2])
        #expect(graph.resolved == [0, 2])
    }

    @Test func unionFindOnlyReadsThePrefixNeededToConfirmDirection() {
        let graph = Input([(0, 1), (1, 0), (0, 2), (1, 2)])
        var witnesses: [Int] = []
        #expect(
            graph.isCyclic(
                using: .unionFind().observing { event in
                    if case .cycleDetected(let edge) = event { witnesses.append(edge) }
                }
            )
        )
        #expect(witnesses == [1])
        #expect(graph.rows == [0, 1])
        #expect(graph.requested == [0, 1])
        #expect(graph.resolved == [0, 1, 0, 1])
    }

    @Test func explicitlyObservedDFSStillFinishesTheTree() {
        let graph = Input([(0, 1), (0, 2), (1, 0), (1, 2)])
        var events: [String] = []
        let strategy = DepthFirstCyclicProperty<Input>().observing { event in
            switch event {
                case .edgeExamined(let edge): events.append("edge \(edge)")
                case .backEdgeTraversed(let edge): events.append("back \(edge)")
                case .vertexFinished(let vertex): events.append("finish \(vertex)")
                default: break
            }
        }
        #expect(graph.isCyclic(using: strategy))
        #expect(events == ["edge 0", "edge 1", "edge 2", "edge 3", "back 2", "finish 2", "finish 1", "finish 0"])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func cyclePathStopsBeforeTheRestOfTheRow() throws {
            let graph = Input([(0, 1), (0, 2), (1, 1), (1, 2)])
            let path = try #require(graph.findCycle())
            #expect(path.vertices == [1, 1])
            #expect(path.edges == [2])
            #expect(graph.requested == [0, 2])
            #expect(graph.resolved == [0, 2])
        }

        @Test func cancelledCycleSearchDoesNotOpenAnyListing() async {
            await Task {
                let input = Input([(0, 0)])
                let result = try? input.withTaskCancellation { graph in
                    withUnsafeCurrentTask { $0?.cancel() }
                    #expect(graph.findCycle() == nil)
                    return true
                }
                #expect(result == nil)
                #expect(input.step == 0)
                #expect(Input([(0, 0)]).findCycle()?.edges == [0])
            }.value
        }
    #endif

    @Test func directedFallbackKeepsTheOriginalRootsAndBackEdge() {
        // The parallel arcs trigger the direction check before the edge list reaches the cycle.
        let graph = Input([(0, 1), (0, 1), (1, 2), (2, 1), (2, 0)])
        var examined: [Int] = []
        var cycles: [Int] = []
        let strategy = UnionFindCyclicProperty<Input>().observing { event in
            switch event {
                case .edgeExamined(let edge): examined.append(edge)
                case .cycleDetected(let edge): cycles.append(edge)
                default: break
            }
        }
        #expect(graph.isCyclic(using: strategy))
        #expect(examined == [0, 1])
        #expect(cycles == [3])
        #expect(graph.listings == 1)
        #expect(graph.scans == 1)
        #expect(graph.rows == [0, 1, 2])
    }

    @Test func parallelArcsAloneAreNotADirectedCycle() {
        let graph = Input([(0, 1), (0, 1)])
        #expect(!graph.isCyclic(using: .unionFind()))
        #expect(graph.listings == 1)
        #expect(graph.rows == [0, 1, 2])
    }

    @Test func forestsAndLoopsNeedNoIncidenceRows() {
        for hasLoop in [false, true] {
            let graph = Input([(0, 1), (1, 2)] + (hasLoop ? [(2, 2)] : []))
            #expect(graph.isCyclic(using: .unionFind()) == hasLoop)
            #expect(graph.listings == 1)
            #expect(graph.rows.isEmpty)
        }
    }

    @Test func bothStrategiesAgreeWithClosedWalksOnEveryThreeVertexGraph() {
        for graph in smallDirectedGraphs(vertexCount: 3) {
            let arcs = graph.edges().map { ($0.source, $0.destination) }
            let cyclic = graph.vertices().contains { start in
                routes(in: graph, from: start, to: start, limit: 3).contains { !$0.isEmpty }
            }
            let dfs = Input(arcs)
            let union = Input(arcs)
            let rows = Input(arcs)
            guard dfs.isCyclic() == cyclic, union.isCyclic(using: .unionFind()) == cyclic,
                Rows(input: rows).isCyclic(using: .unionFind()) == cyclic,
                rows.listings == 1, rows.scans == 0, Set(rows.rows).count == rows.rows.count,
                dfs.listings == 1, union.listings == 1, union.scans == 1,
                Set(dfs.rows).count == dfs.rows.count, Set(union.rows).count == union.rows.count
            else {
                Issue.record("Expected cyclic = \(cyclic) and at most one read of each input for \(arcs)")
                return
            }
        }
    }

    enum Query: CaseIterable {
        case observedDFS, unionFind, decision
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            case path
        #endif
    }

    @Test(arguments: Query.allCases, [false, true])
    func cancellationStopsAtEachReadAndEvent(query: Query, loop: Bool) async {
        let arcs = loop ? [(0, 0)] : [(0, 1), (1, 0), (1, 2)]

        func check(_ input: Input, _ graph: CancellableGraphView<Input>) -> Bool {
            switch query {
                case .observedDFS: return graph.isCyclic(using: .dfs().observing { _ in input.checkpoint() })
                case .unionFind: return graph.isCyclic(using: .unionFind().observing { _ in input.checkpoint() })
                case .decision: return graph.isCyclic()
                #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
                    case .path: return graph.findCycle() != nil
                #endif
            }
        }

        let control = Input(arcs)
        let result = try? control.withTaskCancellation { check(control, $0) }
        #expect(result == true)
        for stop in 0 ..< control.step {
            await Task {
                let input = Input(arcs)
                input.stop = stop
                let completed = try? input.withTaskCancellation { graph in
                    let cyclic = check(input, graph)
                    #expect(!cyclic)
                    return cyclic
                }
                #expect(completed == nil)
                #expect(input.step == stop + 1)
                #expect(Input(arcs).isCyclic(using: .unionFind()))
            }.value
        }
    }

    private struct Link: UndirectedIncidenceGraph, VertexListGraph {
        func vertices() -> [Int] { [0, 1] }
        func outgoingEdges(of vertex: Int) -> [Int] { [vertex] }
        func source(of edge: Int) -> Int? { edge }
        func destination(of edge: Int) -> Int? { 1 - edge }
        func edgeIdentity(of edge: Int) -> Int {
            withUnsafeCurrentTask { $0?.cancel() }
            return 0
        }
    }

    @Test func cancellingTheIdentityReadSuppressesTheTreeEvent() async {
        await Task {
            var late = false
            let completed = try? Link().withTaskCancellation { graph in
                graph.isCyclic(
                    using: .dfs().observing { _ in
                        if Task.isCancelled { late = true }
                    }
                )
            }
            #expect(completed == nil)
            #expect(!late)
        }.value
    }
}

extension SinglePassCycleTests {
    private func checkConfirmation<G: IncidenceGraph & VertexListGraph>(_ graph: G, closing: Int)
    where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
        var examined: [Int] = []
        var witnesses: [Int] = []
        let result = graph.isCyclic(
            using: .unionFind().observing { event in
                switch event {
                    case .edgeExamined(let edge): examined.append(edge)
                    case .cycleDetected(let edge): witnesses.append(edge)
                    default: break
                }
            }
        )
        #expect(result)
        #expect(examined == [0, 1])
        #expect(witnesses == [closing])
    }

    @Test func unionFindReusesTheListedPrefixForDirectedConfirmation() {
        let input = Input([(0, 1), (1, 0), (1, 2), (2, 0)])
        checkConfirmation(input.induced(by: [0, 1, 2]), closing: 1)
        #expect(input.requested == [0, 1])
        #expect(input.rows == [0, 1])
        #expect(input.scans == 0)
    }

    @Test func unionFindConfirmsDirectionInTraversalOrder() {
        let input = Input([(0, 1), (0, 1), (1, 0), (1, 0)])
        checkConfirmation(input.induced(by: [0, 1, 2]).orderingOutgoingEdges(by: >), closing: 3)
        #expect(input.rows == [0, 1])
    }

    @Test func interruptedConfirmationDoesNotPublishACycle() async {
        await Task {
            let input = Input([(0, 1), (0, 1), (1, 0)])
            let selected = input.induced(by: [0, 1, 2]).orderingOutgoingEdges {
                withUnsafeCurrentTask { $0?.cancel() }
                return $0 > $1
            }
            let answer = try? selected.withTaskCancellation { graph in
                let result = graph.isCyclic(
                    using: .unionFind().observing { event in
                        if case .cycleDetected = event { Issue.record("A cancelled search cannot confirm a cycle") }
                    }
                )
                #expect(!result)
                return result
            }
            #expect(answer == nil)
            #expect(input.rows == [0])
        }.value
    }

    @Test(arguments: Query.allCases, [false, true])
    func oneSplitMakesTheRemainingPairADirectedCycle(query: Query, split: Bool) {
        let input = SinglePassLinks()
        let graph = input.filterEdges { !split || $0.source != 2 }
        switch query {
            case .decision:
                #expect(graph.isCyclic() == split)
            case .observedDFS:
                #expect(graph.isCyclic(using: .dfs().observing { _ in }) == split)
            case .unionFind:
                #expect(graph.isCyclic(using: .unionFind()) == split)
            #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
                case .path:
                    #expect(graph.findCycle()?.vertices == (split ? [0, 1, 0] : nil))
            #endif
        }
        #expect(input.listings == 1)
        #expect(input.rows.sorted() == [0, 1, 2])
    }
}
