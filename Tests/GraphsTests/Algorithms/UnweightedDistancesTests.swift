import Graphs
import Testing

private struct UnweightedDistancesTests {
    @Test func distancesCountEdgesInTheReachableComponent() {
        var graph = AdjacencyList()
        let start = graph.addVertex()
        let left = graph.addVertex()
        let right = graph.addVertex()
        let finish = graph.addVertex()
        let isolated = graph.addVertex()
        graph.addEdge(from: start, to: start)
        graph.addEdge(from: start, to: left)
        graph.addEdge(from: start, to: right)
        graph.addEdge(from: left, to: right)
        graph.addEdge(from: right, to: start)
        graph.addEdge(from: right, to: finish)

        #expect(graph.unweightedDistances(from: start) == [start: 0, left: 1, right: 1, finish: 2])
        #expect(graph.unweightedDistances(from: isolated) == [isolated: 0])
        #expect(graph.unweightedDistance(from: start, to: finish) == 2)
        #expect(graph.unweightedDistance(from: isolated, to: finish) == nil)
    }

    @Test func pointQueryStopsAsSoonAsItDiscoversTheDestination() {
        var expanded: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            expanded.append(vertex)
            return vertex == 0 ? [1, 2] : [3]
        }

        #expect(graph.unweightedDistance(from: 0, to: 0) == 0)
        #expect(expanded.isEmpty)
        #expect(graph.unweightedDistance(from: 0, to: 2) == 1)
        #expect(expanded == [0])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func gridDistancesUseTheGivenMapAndRespectFilteredEdges() {
            let grid = GridGraph(width: 4, height: 2)
            let track = grid.filterVertices { $0.x != 2 }
            let start = GridGraph.Vertex(x: 0, y: 1)
            let empty = grid.vertexMap(repeating: Int?.none)
            let distances = track.unweightedDistances(from: start, storingIn: empty)

            #expect(distances[start] == 0)
            #expect(distances[.init(x: 1, y: 0)] == 2)
            #expect(distances[.init(x: 3, y: 1)] == nil)
            #expect(track.unweightedDistance(from: start, to: .init(x: 1, y: 0), storingIn: empty) == 2)
            #expect(track.unweightedDistance(from: start, to: .init(x: 3, y: 1), storingIn: empty) == nil)
            #expect(empty[start] == nil)
        }
    #endif
}
