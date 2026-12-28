import Graphs
import Testing

struct SharedGraphReadTests {
    private final class Line: IncidenceGraph, VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var reads = 0

        func vertices() -> [Int] { [0, 1, 2, 3] }
        func outgoingEdges(of vertex: Int) -> [Int] {
            reads += 1
            return vertex < 3 ? [vertex] : []
        }
        func source(of edge: Int) -> Int? { edge }
        func destination(of edge: Int) -> Int? { edge + 1 }
    }

    @Test func workersShareResultsAndKeepTheirOwnScratchMaps() async {
        let line = Line()
        let topology = line.snapshot()
        let distances = line.shortestPaths(from: 0).bound(to: line).distanceMap
        let index = line.vertexIndex()
        let before = line.reads

        let scores = await withTaskGroup(of: Int.self) { group in
            for vertex in topology.vertices() {
                group.addTask {
                    var scores = index.map(repeating: 0)
                    guard case .finite(let distance) = distances[vertex] else { return -1 }
                    scores[vertex] = distance + topology.outDegree(of: vertex)
                    return index.descriptors.sum(of: scores)
                }
            }
            var results: [Int] = []
            for await score in group { results.append(score) }
            return results.sorted()
        }
        #expect(scores == [1, 2, 3, 3])
        #expect(line.reads == before)
    }

    @Test func invalidatingACopyOnlyClearsTheSharedCache() {
        let line = Line()
        let first = line.memoized()
        let alias = first
        let independent = line.memoized()
        _ = Array(first.outgoingEdges(of: 0))
        _ = Array(alias.outgoingEdges(of: 0))
        _ = Array(independent.outgoingEdges(of: 0))
        #expect(line.reads == 2)
        alias.invalidate()
        _ = Array(independent.outgoingEdges(of: 0))
        #expect(line.reads == 2)
        _ = Array(first.outgoingEdges(of: 0))
        #expect(line.reads == 3)
    }

    @Test func copiesOfAFlowFieldContinueOneSearch() {
        let graph = Line().indexingIncomingEdges()
        var examined: [Int] = []
        let field = graph.flowField(toward: [3], using: .bfs().observing(.vertexExamined) { examined.append($0) })
        let alias = field
        #expect(field[2] == 1)
        #expect(alias[0] == 3)
        let before = examined
        #expect(field.path(from: 0)?.vertices == [0, 1, 2, 3])
        #expect(examined == before)
        #expect(examined == [3, 2, 1, 0])
    }
}
