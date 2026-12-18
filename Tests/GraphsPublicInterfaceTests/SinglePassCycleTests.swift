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

        init(_ arcs: [(Int, Int)]) { self.arcs = arcs }

        func vertices() -> AnyIterator<Int> {
            listings += 1
            return AnyIterator((listings == 1 ? [0, 1, 2] : []).makeIterator())
        }

        func edges() -> AnyIterator<Int> {
            scans += 1
            return AnyIterator((scans == 1 ? Array(arcs.indices) : []).makeIterator())
        }

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            let repeated = rows.contains(vertex)
            rows.append(vertex)
            return AnyIterator(arcs.indices.filter { !repeated && arcs[$0].0 == vertex }.makeIterator())
        }

        func outDegree(of vertex: Int) -> Int { arcs.filter { $0.0 == vertex }.count }
        func source(of edge: Int) -> Int? { arcs[edge].0 }
        func destination(of edge: Int) -> Int? { arcs[edge].1 }
    }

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
}
