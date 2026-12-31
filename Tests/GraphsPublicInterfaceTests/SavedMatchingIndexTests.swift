import Graphs
import Testing

struct SavedMatchingIndexTests {
    private final class Probe {
        var armed = false
        var lateHashes = 0
    }

    private struct Vertex: Hashable {
        let id: Int
        let probe: Probe

        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

        func hash(into hasher: inout Hasher) {
            if probe.armed && id >= 2 {
                if Task.isCancelled {
                    probe.lateHashes += 1
                } else {
                    withUnsafeCurrentTask { $0?.cancel() }
                }
            }
            hasher.combine(id)
        }
    }

    private struct Market: BipartiteGraph, IncidenceGraph {
        let probe = Probe()

        func vertex(_ id: Int) -> Vertex { Vertex(id: id, probe: probe) }
        func leftPartition() -> [Vertex] { stride(from: 0, to: 128, by: 2).map(vertex) }
        func rightPartition() -> [Vertex] { stride(from: 1, to: 128, by: 2).map(vertex) }
        func partition(of vertex: Vertex) -> BipartitePartition? { vertex.id.isMultiple(of: 2) ? .left : .right }
        func outgoingEdges(of vertex: Vertex) -> [Int] { vertex.id == 1 ? [0] : [] }
        func source(of edge: Int) -> Vertex? { vertex(1) }
        func destination(of edge: Int) -> Vertex? {
            // Only hashing an isolated vertex while assembling the result can cancel.
            probe.armed = true
            return vertex(0)
        }
    }

    @Test func cancellableRestorationPreservesOrderAndBothSides() throws {
        var input = KeyedGraph<Int, NoValue, Int>()
        for vertex in 0 ..< 6 { input.addVertex(vertex) }
        let forward = input.addEdge(from: 0, to: 3, value: 1)
        let reverse = input.addEdge(from: 4, to: 1, value: 2)
        let jobs = try #require(input.bipartiteView { $0 < 3 ? .left : .right })
        try jobs.withTaskCancellation { graph in
            let saved = try #require(MatchingResult(matchingEdges: [reverse, forward], in: graph))
            #expect(saved.matchingEdges == [reverse, forward])
            #expect(saved[0] == 3 && saved[3] == 0)
            #expect(saved[1] == 4 && saved[4] == 1)
            #expect(saved.matchedVertices == [0, 1, 3, 4])
            #expect(saved.matchedLeftVertices == [0, 1])
            #expect(saved.matchedRightVertices == [3, 4])
            #expect(saved.unmatchedLeftVertices == [2])
            #expect(saved.unmatchedRightVertices == [5])
            #expect(saved.unmatchedVertices == [2, 5])
            #expect(try saved.verify(in: graph).count == 2)
        }
    }

    @Test func cancellationWhileIndexingUnmatchedVerticesStopsRestoration() async {
        await Task {
            let market = Market()
            _ = try? market.withTaskCancellation { graph in
                #expect(MatchingResult(matchingEdges: [0], in: graph) == nil)
            }
            #expect(Task.isCancelled)
            #expect(market.probe.lateHashes == 0)

            let saved = MatchingResult(matchingEdges: [0], in: market)
            #expect(saved?.partner(of: market.vertex(0)) == market.vertex(1))
            #expect(saved?.unmatchedLeftVertices.count == 63)
            #expect(saved?.unmatchedRightVertices.count == 63)
            #expect(saved?.unmatchedVertices.count == 126)
        }.value
    }
}
