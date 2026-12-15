import Graphs
import Testing

struct RoutingCustomizationTests {

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func takesTighterLowerBound() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let h = Heuristic<InlineGraph<Int, SimpleEdge<Int>>, UInt> { vertex, _ in vertex == 0 ? 2 : 0 }
            let estimate = h.maximum(with: .init { vertex, _ in vertex == 1 ? 1 : 0 })
            #expect([0, 1, 2].map { estimate.estimatedCost($0, graph) } == [2, 1, 0])
            #expect(graph.shortestPath(from: 0, to: 2, using: .aStar(weight: .unit, heuristic: estimate))?.edges.count == 2)
        }
    #endif
    #if !GRAPHS_USES_TRAITS || (GRAPHS_PATHFINDING && GRAPHS_GRID_GRAPH)
        @Test func proceduralWallsMatchSets() {
            let floor = GridGraph(width: 4, height: 4)
            let a = GridGraph.Vertex(x: 0, y: 0)
            let b = GridGraph.Vertex(x: 3, y: 3)
            let wall = Set([GridGraph.Vertex(x: 1, y: 1)])
            let jump = floor.shortestPath(from: a, to: b, using: .jumpPointSearch(blocked: wall.contains))
            #expect(jump?.vertices == floor.shortestPath(from: a, to: b, using: .jumpPointSearch(blocked: wall))?.vertices)
            let theta = floor.waypoints(from: a, to: b, using: .thetaStar(blocked: wall.contains))
            #expect(theta == floor.waypoints(from: a, to: b, using: .thetaStar(blocked: wall)))
        }
    #endif
    #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
        @Test func conflictRepairRespectsAgentPermissions() {
            let graph = InlineGraph(edges: [(0, 2), (1, 2), (2, 3), (2, 4)])
            let routes = graph.agentSchedules(
                for: [(from: 0, to: 3), (from: 1, to: 4)],
                using: .conflictBasedSearch(maximumSteps: 3).allowingMove { agent, from, to, tick in
                    agent != 0 || tick != 1 || from != to
                }
            )
            #expect(routes == [[0, 2, 3], [1, 1, 2, 4]])
        }

        @Test func legalWaitsAndFinalArrival() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let delayed = graph.agentSchedules(
                for: [(from: 0, to: 2)],
                using: .conflictBasedSearch(maximumSteps: 3)
                    .allowingMove { _, from, to, tick in !(from == 2 && to == 2 && tick == 3) }
                    .allowingMove { _, _, to, tick in tick != 1 || to == 0 }
            )
            #expect(delayed == [[0, 0, 1, 2]])
            let invalid = graph.agentSchedules(for: [(from: 0, to: 2)], using: .conflictBasedSearch(maximumSteps: 3).allowingMove { _, _, _, tick in tick > 0 })
            #expect(invalid == nil)
        }
    #endif

}
