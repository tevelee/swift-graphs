import Graphs
import Testing

struct EndpointDispatchTests {
    // Report which query ran even when both produce the same routes.
    private struct Routes: ShortestPathUntilAlgorithm, AllShortestPathsUntilAlgorithm {
        typealias Graph = InlineGraph<Int, SimpleEdge<Int>>
        typealias Weight = Int
        typealias Route = GraphPath<Int, SimpleEdge<Int>>
        enum Event { case destination, predicate }
        let record: (Event) -> Void

        func shortestPath(
            from source: Int,
            to destination: Int,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Route? {
            record(.destination)
            return graph.shortestPath(from: source, to: destination)
        }

        func shortestPath(
            from source: Int,
            until condition: @escaping (Int) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Route? {
            record(.predicate)
            return graph.shortestPath(from: source, until: condition)
        }

        func allShortestPaths(
            from source: Int,
            to destination: Int,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> [Route] {
            record(.destination)
            return graph.allShortestPaths(from: source, to: destination)
        }

        func allShortestPaths(
            from source: Int,
            until condition: @escaping (Int) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> [Route] {
            record(.predicate)
            return graph.allShortestPaths(from: source, until: condition, using: .bfs().recordingAllPredecessors())
        }
    }

    @Test func omittedObservationKeepsTheDestinationOverload() {
        let graph = Routes.Graph(edges: [(0, 1)])
        var calls: [Routes.Event] = []
        let routes = Routes { calls.append($0) }
        #expect(routes.shortestPath(from: 0, to: 1, in: graph)?.vertices == [0, 1])
        #expect(routes.allShortestPaths(from: 0, to: 1, in: graph).count == 1)
        #expect(routes.shortestPath(from: 0, to: 1, in: graph, observation: nil)?.vertices == [0, 1])
        #expect(routes.allShortestPaths(from: 0, to: 1, in: graph, observation: nil).count == 1)
        #expect(calls == [.destination, .destination, .destination, .destination])
    }
}
