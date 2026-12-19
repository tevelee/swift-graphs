import Graphs
import Testing

struct ProposedPartitionTests {
    private struct Proposal<G: IncidenceGraph>: BipartitionAlgorithm where G.VertexDescriptor == Int {
        typealias Graph = G
        typealias Event = Int
        let left: [Int]
        let right: [Int]

        func color(in graph: G, observation: AlgorithmObservation<Int>?, assign: (Int, BipartitePartition) -> Void) -> Bool {
            for vertex in left {
                observation?.receive(vertex)
                assign(vertex, .left)
            }
            for vertex in right {
                observation?.receive(vertex)
                assign(vertex, .right)
            }
            return true
        }
    }

    private typealias Network = InlineGraph<Int, SimpleEdge<Int>>

    @Test func aViewRequiresExactlyOneSidePerVertexIncludingIsolates() {
        let graph = Network(vertices: [0, 1, 2]) { $0 == 1 ? [0] : [] }
        for left in [[0], [0, 2, 2], [0, 2, 1], [0, 3], [0, 2, 3]] {
            let strategy = Proposal<Network>(left: left, right: [1])
            #expect(graph.bipartiteView(using: strategy) == nil, "left side \\(left)")
        }
    }

    @Test func aSavedPartitionCanBecomeInvalidAfterAnEdit() {
        let sides = Proposal<Network>(left: [2, 0], right: [1])
        let graph = Network(edges: [(1, 0), (1, 2), (1, 0)])
        var seen: [Int] = []
        let view = graph.bipartiteView(using: sides.observing { seen.append($0) })
        #expect(view?.leftPartition().elements == [2, 0])
        #expect(view?.rightPartition().elements == [1])
        #expect(view?.outDegree(of: 1) == 3)
        #expect(seen == [2, 0, 1])
        for edge in [(0, 2), (2, 0), (1, 1)] {
            let edited = Network(edges: [(1, 0), (1, 2), edge])
            #expect(BipartiteGraphView(edited, using: sides.observing { _ in }) == nil)
        }
    }

    @Test func proposedSidesAgreeWithAllThreeVertexGraphs() {
        let vertices = [0, 1, 2]
        for mask in 0 ..< 512 {
            let arcs = vertices.map { source in
                vertices.filter { mask & (1 << (3 * source + $0)) != 0 }
            }
            let graph = Network(vertices: vertices) { arcs[$0] }
            for split in 0 ..< 8 {
                func onLeft(_ v: Int) -> Bool { split & (1 << v) != 0 }
                let valid = vertices.allSatisfy { source in
                    arcs[source].allSatisfy { onLeft(source) != onLeft($0) }
                }
                let proposal = Proposal<Network>(left: vertices.filter(onLeft), right: vertices.filter { !onLeft($0) })
                if (graph.bipartiteView(using: proposal) != nil) != valid {
                    Issue.record("Graph \(mask), partition \(split), expected \(valid)")
                    return
                }
            }
        }
    }

    enum Query: CaseIterable, Sendable {
        case check, sides, view
    }

    @Test(arguments: Query.allCases, [false, true])
    func interruptedStrategiesCannotPublishAssignments(_ query: Query, cancelBefore: Bool) async {
        await Task {
            let input = Network(edges: [(1, 0)])
            _ = try? input.withTaskCancellation { graph in
                var seen: [Int] = []
                let strategy = Proposal<CancellableGraphView<Network>>(left: [0], right: [1]).observing { vertex in
                    seen.append(vertex)
                    if vertex == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                }
                if cancelBefore { withUnsafeCurrentTask { $0?.cancel() } }
                switch query {
                    case .check: #expect(!graph.isBipartite(using: strategy))
                    case .sides: #expect(graph.bipartition(using: strategy) == nil)
                    case .view: #expect(graph.bipartiteView(using: strategy) == nil)
                }
                #expect(seen == (cancelBefore ? [] : [0, 1]))
            }
            #expect(Task.isCancelled)
            let ordinary = Proposal<Network>(left: [0], right: [1])
            #expect(input.isBipartite(using: ordinary))
            #expect(input.bipartition(using: ordinary)?.left == [0])
            #expect(input.bipartiteView(using: ordinary)?.partition(of: 1) == .right)
        }.value
    }
}
