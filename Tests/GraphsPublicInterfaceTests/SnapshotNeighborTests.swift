import Graphs
import Testing

struct SnapshotNeighborTests {
    private func neighbors<G: AdjacencyGraph>(_ graph: G, of vertex: G.VertexDescriptor) -> [G.VertexDescriptor] {
        Array(graph.adjacentVertices(of: vertex))
    }

    @Test func aSnapshotKeepsParallelStepsAndNeverReopensTheProvider() {
        var requests: [Int] = []
        let graph = LazyIncidenceGraph(neighbors: { (vertex: Int) in
            requests.append(vertex)
            return vertex == 0 ? [1, 0, 1, 2] : []
        })
        let saved = graph.snapshot(reachableFrom: [0])
        let reads = requests
        #expect(neighbors(saved, of: 0) == [1, 0, 1, 2])
        #expect(neighbors(saved, of: 1).isEmpty)
        #expect(neighbors(saved, of: 9).isEmpty)
        #expect(requests == reads)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func theSameClientCanReadAGridAndItsSnapshot() {
            let grid = GridGraph(width: 2, height: 2, allowedDirections: [.down, .right])
            let start = GridGraph.Vertex(x: 0, y: 0)
            let below = GridGraph.Vertex(x: 0, y: 1)
            let right = GridGraph.Vertex(x: 1, y: 0)
            let end = GridGraph.Vertex(x: 1, y: 1)
            let outside = GridGraph.Vertex(x: -1, y: 0)
            let saved = grid.snapshot()
            #expect(neighbors(grid, of: start) == [below, right])
            #expect(neighbors(grid, of: end).isEmpty)
            #expect(neighbors(grid, of: outside).isEmpty)
            #expect(neighbors(grid.reversed(), of: end) == [right, below])
            #expect(neighbors(grid.filterVertices { $0 != below }, of: start) == [right])
            for vertex in [start, below, right, end, outside] {
                #expect(neighbors(saved, of: vertex) == neighbors(grid, of: vertex))
            }
        }
    #endif
}
