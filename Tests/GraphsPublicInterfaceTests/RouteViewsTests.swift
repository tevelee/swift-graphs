import Graphs
import Testing

@Test func optimalSubgraphSkipsUnrelatedBranches() throws {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3), (0, 4), (1, 2)])
    let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
    let view = try #require(saved.predecessorSubgraph(to: 3, in: graph))
    #expect(Set(view.vertices()) == [0, 1, 2, 3])
    #expect(Array(view.successors(of: 1)) == [3])
    #expect(saved.predecessorSubgraph(to: 99, in: graph) == nil)
    #expect(saved.predecessorSubgraph(to: 0, in: graph)?.vertexCount == 1)
}

@Test func flowFieldPointsAlongOriginalEdges() {
    let graph = WeightedGraph<Int, UInt> {
        (0, 1, 1)
        (1, 2, 1)
        (1, 3, 1)
        (4, 0, 1)
    }
    let field = graph.flowField(toward: [2, 3], using: .bfs())
    #expect(field.path(from: 0)?.vertices == [0, 1, 2])
    #expect(field.path(from: 2)?.vertices == [2])
    #expect(field.path(from: 99) == nil)
    #expect(field.nextStep(from: 0) == 1)
    #expect(field.destination(from: 4) == 2)
    #expect(field.distance(from: 4) == 3)
    #expect(field.nextEdge(from: 2) == nil)
    #expect(field.nextEdge(from: 99) == nil)
    #expect(field.nextStep(from: 2) == nil)
    #expect(field.nextStep(from: 99) == nil)
    #expect(graph.flowField(toward: [], using: .bfs()).path(from: 0) == nil)
    let limited = graph.flowField(toward: [2], using: .bfs().stoppingAfterDiscovering(2))
    #expect(limited.path(from: 1)?.vertices == [1, 2])
    #expect(limited.path(from: 0) == nil)
    #expect(graph.flowField(toward: [], using: .bfs()).distance(from: 0) == nil)
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func flowFieldKeepsTheChosenParallelEdge() throws {
        let trains = WeightedGraph<Int, UInt> {
            (0, 1, 8)
            (0, 1, 2)
            (1, 2, 1)
        }
        let field = trains.flowField(toward: [2], using: .dijkstra(weight: .value))
        let first = try #require(field.nextEdge(from: 0))
        let route = try #require(field.path(from: 0))
        #expect(route.vertices == [0, 1, 2])
        #expect(route.edges.first == first)
        #expect(route.edges.map { trains[$0] } == [2, 1])
        #expect(trains.source(of: first) == 0)
        #expect(trains.destination(of: first) == 1)
        #expect(trains[first] == 2)
        #expect(field.nextStep(from: 0) == 1)
        #expect(field.distance(from: 0) == 3)
        #expect(field.nextEdge(from: 0) == first)
    }

    @Test func cyclicOptimalEdgesAndDirectedCosts() throws {
        let roads = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 0)
            (2, 1, 0)
            (1, 3, 1)
            (0, 3, 7)
        }
        let field = roads.flowField(toward: [3], using: .dijkstra(weight: .value))
        #expect(field.distance(from: 0) == 2)
        #expect(field.nextStep(from: 0) == 1)
        #expect(field.nextStep(from: 2) == 1)
        #expect(field.nextStep(from: 1) == 3)
        let saved = roads.shortestPaths(from: 0, using: .dijkstra(weight: .value).recordingAllPredecessors())
        let view = try #require(saved.predecessorSubgraph(to: 3, in: roads))
        #expect(view.edgeCount == 4)
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func predecessorRootDoesNotAcquireIncomingCycleEdges() throws {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 0)
            (1, 0, 0)
            (0, 2, 1)
        }
        let paths = graph.shortestPaths(from: 0, using: .dijkstra(weight: .value).recordingAllPredecessors())
        let view = try #require(paths.predecessorSubgraph(to: 2, in: graph))
        #expect(Set(view.vertices()) == [0, 2])
        #expect(view.edgeCount == 1)
    }
#endif
