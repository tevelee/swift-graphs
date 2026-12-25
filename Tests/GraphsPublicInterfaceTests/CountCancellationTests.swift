import Graphs
import Testing

struct CountCancellationTests {
    private final class Loop: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        let stop: Int
        var reads: [String] = []

        init(stop: Int) { self.stop = stop }

        func read(_ operation: String) -> Int {
            reads.append(operation)
            if reads.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
            return 1
        }

        func vertices() -> [Int] { [0] }
        func edges() -> [Int] { [0] }
        func outgoingEdges(of vertex: Int) -> [Int] { [0] }
        func incomingEdges(of vertex: Int) -> [Int] { [0] }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 0 }
        var vertexCount: Int { read("vertices") }
        var edgeCount: Int { read("edges") }
        func outDegree(of vertex: Int) -> Int { read("out") }
        func inDegree(of vertex: Int) -> Int { read("in") }
    }

    @Test(arguments: 1 ... 3, [false, true])
    func forestCountRequiresBothCompletedCounts(stop: Int, checked: Bool) async throws {
        struct Link: Forest, VertexListGraph, EdgeListGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let counts: Loop

            func vertices() -> [Int] { [0, 1] }
            func edges() -> [Int] { [0] }
            func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0] : [] }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { 1 }
            var vertexCount: Int { counts.read("vertices") + 1 }
            var edgeCount: Int { counts.read("edges") }
        }

        try await Task {
            let input = Loop(stop: stop)
            let forest = Link(counts: input)
            let view = try forest.withTaskCancellation { $0 }
            _ = input.read("before")
            let count = checked ? view.treeCount : forest.treeCount
            #expect(Task.isCancelled)
            #expect(count == (checked ? 0 : 1))
            let reads = ["before", "vertices", "edges"]
            #expect(input.reads == Array(reads.prefix(checked ? stop : reads.count)))
        }.value
    }

    @Test(arguments: 1 ... 5)
    func countsDiscardTheCancellingReadAndSkipLaterGetters(stop: Int) async {
        await Task {
            let input = Loop(stop: stop)
            let result = try? input.withTaskCancellation { view in
                _ = input.read("before")
                let counts = [view.vertexCount, view.edgeCount, view.inDegree(of: 0), view.outDegree(of: 0)]
                #expect(counts == (2 ... 5).map { $0 < stop ? 1 : 0 })
                return counts
            }
            #expect(result == nil)
            #expect(input.reads == Array(["before", "vertices", "edges", "in", "out"].prefix(stop)))
        }.value
    }

    @Test(arguments: 1 ... 4, [false, true])
    func undirectedRowsDiscardBothPartsAfterCancellation(stop: Int, incoming: Bool) async {
        await Task {
            let input = Loop(stop: stop)
            let result = try? input.withTaskCancellation { view in
                let graph = view.undirected()
                _ = input.read("before")
                let count = incoming ? graph.inDegree(of: 0) : graph.outDegree(of: 0)
                #expect(count == (stop <= 3 ? 0 : 2))
                return count
            }
            #expect(result == (stop <= 3 ? nil : 2))
            #expect(input.reads == Array(["before", "out", "in"].prefix(stop)))
        }.value
    }

    @Test func ordinaryUndirectedDegreeFinishesBothReads() async {
        await Task {
            let input = Loop(stop: 1)
            #expect(input.undirected().outDegree(of: 0) == 2)
            #expect(input.reads == ["out", "in"])
        }.value
    }

    @Test(arguments: 1 ... 3, [false, true])
    func totalDegreeDiscardsBothPartsAfterCancellation(stop: Int, reversed: Bool) async {
        await Task {
            let input = Loop(stop: stop)
            let result = try? input.withTaskCancellation { view in
                _ = input.read("before")
                let count = reversed ? view.reversed().degree(of: 0) : view.degree(of: 0)
                #expect(count == 0)
                return count
            }
            #expect(result == nil)
            let reads = reversed ? ["before", "out", "in"] : ["before", "in", "out"]
            #expect(input.reads == Array(reads.prefix(stop)))
        }.value
    }

    enum Scan: CaseIterable, Sendable {
        case vertices, edges, outgoing, incoming, induced, memoized
        #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
            case transitions
        #endif
    }

    @Test(arguments: Scan.allCases, 0 ... 4)
    func interruptedScansDiscardTheAcceptedPrefix(scan: Scan, stop: Int) async {
        for mask in 0 ..< 16 {
            await Task {
                let input = InlineGraph(vertices: 0 ..< 4) { vertex in vertex == 0 ? [0, 1, 2, 3] : [] }
                var calls = 0
                func keep(_ vertex: Int) -> Bool {
                    calls += 1
                    if calls == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    return mask & (1 << vertex) != 0
                }
                var count = -1
                let result = try? input.indexingIncomingEdges().withTaskCancellation { view in
                    let filtered = view.filterEdges { keep($0.destination) }
                    switch scan {
                        case .vertices: count = view.filterVertices(where: keep).vertexCount
                        case .edges: count = filtered.edgeCount
                        case .outgoing: count = filtered.outDegree(of: 0)
                        case .incoming: count = view.reversed().filterEdges { keep($0.destination) }.inDegree(of: 0)
                        case .induced: count = filtered.induced(by: 0 ..< 4).edgeCount
                        case .memoized: count = view.induced(by: 0 ..< 4).filterEdges { keep($0.destination) }.memoized().edgeCount
                        #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
                            case .transitions:
                                let expanded = view.expanded(initialState: 0) { _, edge in keep(edge.destination) ? 0 : nil }
                                count = expanded.outDegree(of: expanded.start(at: 0))
                        #endif
                    }
                    return count
                }
                #expect(count == (stop == 0 ? mask.nonzeroBitCount : 0), "Mask \(mask)")
                #expect(result == (stop == 0 ? mask.nonzeroBitCount : nil), "Mask \(mask)")
                if stop > 0 { #expect(calls == stop) }
            }.value
        }
    }
}
