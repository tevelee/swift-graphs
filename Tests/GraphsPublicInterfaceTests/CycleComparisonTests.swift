import Graphs
import Testing

struct CycleComparisonTests {
    private final class Probe {
        var foundTarget = false
        var comparisonsAfterCancellation = 0
    }

    private struct Vertex: Hashable {
        let id: Int
        let probe: Probe
        var closing = false

        func hash(into hasher: inout Hasher) { hasher.combine(id) }

        static func == (lhs: Self, rhs: Self) -> Bool {
            // The first successful lookup identifies the target of the closing edge.
            // Cancel if the algorithm compares that endpoint again to build the result.
            if lhs.closing || rhs.closing {
                let probe = lhs.probe
                if Task.isCancelled { probe.comparisonsAfterCancellation += 1 }
                if probe.foundTarget { withUnsafeCurrentTask { $0?.cancel() } }
                if lhs.id == rhs.id { probe.foundTarget = true }
            }
            return lhs.id == rhs.id
        }
    }

    private struct Ring: VertexListGraph, EdgeListGraph, IncidenceGraph {
        let count: Int
        let probe = Probe()

        func vertices() -> [Vertex] { (0 ..< count).map { Vertex(id: $0, probe: probe) } }
        func edges() -> Range<Int> { 0 ..< count }
        func outgoingEdges(of vertex: Vertex) -> [Int] { [vertex.id] }
        func source(of edge: Int) -> Vertex? { Vertex(id: edge, probe: probe) }
        func destination(of edge: Int) -> Vertex? {
            Vertex(id: (edge + 1) % count, probe: probe, closing: edge == count - 1)
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test(arguments: [1, 8]) func cyclePath(count: Int) async {
            await Task {
                let ring = Ring(count: count)
                let completed = try? ring.withTaskCancellation { graph in
                    let path = graph.findCycle()
                    #expect(path?.edges == Array(0 ..< count))
                    return true
                }
                #expect(completed == true)
                #expect(ring.probe.comparisonsAfterCancellation == 0)
            }.value
        }

        @Test(arguments: [1, 8]) func topologicalCycle(count: Int) async {
            await Task {
                let ring = Ring(count: count)
                let completed = try? ring.withTaskCancellation { graph in
                    let order = graph.topologicalSort(using: .dfs())
                    #expect(order.cycleVertices.map(\.id) == Array(0 ..< count))
                    return true
                }
                #expect(completed == true)
                #expect(ring.probe.comparisonsAfterCancellation == 0)
            }.value
        }
    #endif

    @Test func unionFindLoop() async {
        await Task {
            let ring = Ring(count: 1)
            var observed = false
            let cyclic = try? ring.withTaskCancellation { graph in
                graph.isCyclic(
                    using: .unionFind().observing { event in
                        if case .cycleDetected = event {
                            #expect(!Task.isCancelled)
                            observed = true
                        }
                    }
                )
            }
            #expect(cyclic == true)
            #expect(observed)
        }.value
    }
}
