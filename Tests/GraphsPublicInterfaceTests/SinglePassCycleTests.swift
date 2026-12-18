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
        let strategy = DFSCyclicPropertyAlgorithm<Input>().observing { event in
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
        let strategy = UnionFindCyclicPropertyAlgorithm<Input>().observing { event in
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
            guard dfs.isCyclic() == cyclic, union.isCyclic(using: .unionFind()) == cyclic,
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
