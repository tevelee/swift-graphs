import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func projectsOnlyFiniteDistances() {
        let graph = InlineGraph(edges: [(0, 1), (2, 3)])
        let strategy = Dijkstra<InlineGraph<Int, SimpleEdge<Int>>, UInt>(weight: .unit)
        let costs = graph.shortestDistances(from: 0, using: strategy.distancesOnly())
        #expect(costs == [0: 0, 1: 1])
    }
#endif
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func negativeCycleDoesNotWriteTentativeLabels() {
        let graph = InlineGraph(edges: [(1, 2), (2, 2)])
        let strategy = BellmanFord<InlineGraph<Int, SimpleEdge<Int>>, Int>(weight: .uniform(-1))
        let rows = graph.shortestDistances(from: 1, using: strategy.distancesOnly())
        #expect(rows.isEmpty)
    }
#endif

struct DistanceDispatchTests {
    private struct EdgelessRoutes: SingleSourceShortestPathAlgorithm, ShortestDistancesAlgorithm {
        typealias Graph = InlineGraph<Int, SimpleEdge<Int>>
        typealias Weight = Int
        typealias Distance = Int
        enum Event { case tree, row }

        func shortestPaths(
            from source: Int,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int> {
            observation?.receive(.tree)
            return .init(source: source, distances: [source: .finite(0)], predecessors: [:], hasNegativeCycle: false)
        }

        func shortestDistances<Map: MutablePropertyMap<Int, Int?>>(
            from source: Int,
            in graph: Graph,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            observation?.receive(.row)
            distances[source] = 0
            return true
        }
    }

    @Test func returningAMapUsesTheSameWriterWithOrWithoutAnObserver() {
        let graph = EdgelessRoutes.Graph(vertices: [0]) { _ in [] }
        let routes = EdgelessRoutes()
        let empty = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        var events: [EdgelessRoutes.Event] = []
        let observer = AlgorithmObservation<EdgelessRoutes.Event> { events.append($0) }
        let direct = routes.shortestDistances(from: 0, in: graph, storingIn: empty, observation: observer)
        var forwarded = empty
        graph.shortestDistances(from: 0, storingIn: &forwarded, using: routes.observing(observer.receive))
        #expect(direct[0] == 0 && forwarded[0] == 0)
        #expect(events == [.row, .row])

        events.removeAll()
        let projected = routes.distancesOnly().shortestDistances(from: 0, in: graph, storingIn: empty, observation: observer)
        #expect(projected[0] == 0)
        #expect(events == [.tree])
    }
}
