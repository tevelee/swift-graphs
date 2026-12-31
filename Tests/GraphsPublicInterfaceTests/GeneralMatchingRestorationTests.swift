import Graphs
import Testing

struct GeneralMatchingRestorationTests {
    @Test func pairsOnAnOddCycle() throws {
        let edges = [(0, 1), (2, 1), (2, 0), (3, 4), (0, 0)].map { SimpleEdge(source: $0.0, destination: $0.1) }
        let graph = InlineGraph(vertices: 0 ..< 6, edges: edges)
        let selected = [edges[3], edges[1]]
        let matching = try #require(GeneralMatchingResult(matchingEdges: selected.lazy, in: graph))
        #expect(matching.matchingEdges == selected)
        #expect(matching[1] == 2 && matching[2] == 1)
        #expect(matching.unmatchedVertices == [0, 5])
        #expect(matching.edges().map(\.base) == selected)
        #expect(matching.outgoingEdges(of: 1).first?.base == edges[1])
        #expect(GeneralMatchingResult(matchingEdges: [], in: graph)?.unmatchedVertices == Set(0 ..< 6))
        for invalid in [[edges[4]], [edges[0], edges[0]], [edges[0], edges[1]], [SimpleEdge(source: 1, destination: 9)]] {
            #expect(GeneralMatchingResult(matchingEdges: invalid, in: graph) == nil)
        }
    }

    private struct Offer {
        let id: Int
    }

    private final class Market: IncidenceGraph, VertexListGraph {
        var listings = 0
        var sources: [Int] = []
        var destinations: [Int] = []
        func vertices() -> [Int] {
            listings += 1
            return [0, 1, 2]
        }
        func outgoingEdges(of vertex: Int) -> [Offer] {
            Issue.record("Restoring a matching needs only the supplied descriptors")
            return []
        }
        func source(of edge: Offer) -> Int? {
            sources.append(edge.id)
            return edge.id >= 0 ? 1 : nil
        }
        func destination(of edge: Offer) -> Int? {
            destinations.append(edge.id)
            return edge.id < 2 ? 0 : nil
        }
    }

    @Test func opaqueEdgesNeedNoEnumeration() throws {
        let graph = Market()
        let selected = try #require(GeneralMatchingResult(matchingEdges: [Offer(id: 1)], in: graph))
        #expect(selected.matchingEdges.first?.id == 1)
        #expect(selected[1] == 0 && selected.isUnmatched(2))
        #expect(graph.listings == 1 && graph.sources == [1] && graph.destinations == [1])
        for id in [-1, 2] {
            let input = [Offer(id: id), Offer(id: 0)]
            #expect(GeneralMatchingResult(matchingEdges: input, in: graph) == nil)
        }
        #expect(graph.sources == [1, -1, 2])
        #expect(graph.destinations == [1, 2])
    }

    @Test func interruptedSelectionDiscardsEarlierPairs() async {
        await Task {
            let market = Market()
            _ = try? market.withTaskCancellation { graph in
                let selected = [0, 1].lazy.map { id in
                    if id == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                    return Offer(id: id)
                }
                #expect(GeneralMatchingResult(matchingEdges: selected, in: graph) == nil)
            }
            #expect(Task.isCancelled)
            #expect(market.sources == [0] && market.destinations == [0])
        }.value
    }
}
