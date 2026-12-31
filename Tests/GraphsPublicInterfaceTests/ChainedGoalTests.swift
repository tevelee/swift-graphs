import Graphs
import Testing

struct ChainedGoalTests {
    @Test func reusableGoalsCanBeUpdatedWithoutChangingTheOriginal() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
        let stops = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().until { $0 == 1 || $0 == 3 }
        var terminal = stops
        terminal = terminal.until { $0 == 3 }
        #expect(graph.shortestPath(from: 0, using: stops)?.vertices == [0, 1])
        #expect(graph.shortestPath(from: 2, using: stops)?.vertices == [2, 3])
        #expect(graph.shortestDistance(from: 0, using: terminal) == 3)
        #expect(graph.shortestDistance(from: 0, using: stops) == 1)
        #expect(graph.shortestPath(from: 0, to: 2, using: stops)?.vertices == [0, 1, 2])
        #expect(graph.shortestDistance(from: 0, until: { $0 == 2 }, using: stops) == 2)
        #expect(graph.shortestPath(from: 0, using: .bfs().until { $0 == 0 })?.vertices == [0])
        #expect(graph.shortestPath(from: 0, using: .bfs().until { _ in false }) == nil)
    }

    @Test func explicitDestinationsOverrideTheGoalWhenStreamingTiedRoutes() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3)])
        var starts = 0
        var checks = 0
        let routes = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().recordingAllPredecessors()
            .observing(.vertexExamined) { if $0 == 0 { starts += 1 } }
            .until { vertex in
                checks += 1
                return vertex == 1
            }
        var seen: [Int] = []
        let paths = graph.lazy.allShortestPaths(from: 0, to: 3, using: routes)
            .observing(.vertexExamined) { seen.append($0) }
        #expect(starts == 0 && seen.isEmpty)
        let expected = [[0, 1, 3], [0, 2, 3]]
        #expect(paths.map(\.vertices) == expected)
        #expect(starts == 1 && seen.first == 0)
        #expect(paths.map(\.vertices) == expected)
        #expect(starts == 2 && checks == 0)
        #expect(graph.allShortestPaths(from: 0, using: routes).map(\.vertices) == [[0, 1]])
        #expect(checks > 0)
    }

    @Test func aGenericClientCanAttachAGoalToACustomDistanceStrategy() {
        struct Stop { let id: Int }
        typealias Network = LazyIncidenceGraph<Stop, SimpleEdge<Stop>, [SimpleEdge<Stop>]>
        struct Fare: ShortestDistanceAlgorithm {
            typealias Graph = Network
            typealias Event = Never
            typealias Distance = Int
            func shortestDistance(
                from source: Stop,
                until isGoal: (Stop) -> Bool,
                in graph: Network,
                observation: AlgorithmObservation<Never>?
            ) -> Int? {
                if isGoal(source) { return 0 }
                return graph.outgoingEdges(of: source).contains { isGoal($0.destination) } ? 7 : nil
            }
        }
        func run<A: ShortestDistanceAlgorithm<Network, Int>>(_ strategy: A, from start: Stop) -> Int? {
            let graph = Network(edges: { [SimpleEdge(source: $0, destination: Stop(id: 1))] })
            return graph.shortestDistance(from: start, using: strategy.until { $0.id == 1 })
        }
        #expect(run(Fare(), from: Stop(id: 1)) == 0)
        #expect(run(Fare(), from: Stop(id: 0)) == 7)
    }

    @Test func replacingAnObservedGoalKeepsTheStrategyAndHandlerOrder() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        var events: [String] = []
        let original = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>()
            .observing(.vertexExamined) { events.append("first \($0)") }
            .until { $0 == 1 }
            .observing(.vertexExamined) { events.append("second \($0)") }
            .observing(.vertexExamined) { events.append("third \($0)") }
        var route = original
        route = route.until { $0 == 2 }
        #expect(graph.shortestPath(from: 0, using: route)?.vertices == [0, 1, 2])
        #expect(events == (0 ... 2).flatMap { ["first \($0)", "second \($0)", "third \($0)"] })
        #expect(graph.shortestDistance(from: 0, using: original) == 1)
        #expect(graph.shortestDistance(from: 0, to: 0, using: route) == 0)
    }

    @Test func replacingAnObservedGoalReleasesThePreviousPredicate() {
        final class Stop {
            let id: Int
            init(_ id: Int) { self.id = id }
        }
        weak var previous: Stop?
        func makeGoal() -> (Int) -> Bool {
            let stop = Stop(1)
            previous = stop
            return { $0 == stop.id }
        }
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3)])
        let routes = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>()
            .recordingAllPredecessors()
            .until(makeGoal())
            .observing(.vertexExamined) { _ in }
            .until { $0 == 3 }
        #expect(graph.allShortestPaths(from: 0, using: routes).map(\.vertices) == [[0, 1, 3], [0, 2, 3]])
        withExtendedLifetime(routes) { #expect(previous == nil) }
    }

    @Test func observersCanSurroundTheGoal() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        var seen: [Int] = []
        let path = graph.shortestPath(
            from: 0,
            using: .bfs().observing(.vertexExamined) { seen.append($0) }
                .until { $0 == 1 }
                .observing(.vertexExamined) { seen.append($0) }
        )
        #expect(path?.vertices == [0, 1])
        #expect(seen == [0, 0, 1, 1])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightedGoalsUseTheConfiguredStrategy() {
            let graph = WeightedGraph<Int, UInt> {
                (0, 1, 9)
                (0, 2, 2)
                (2, 3, 1)
            }
            let path = graph.shortestPath(from: 0, using: .dijkstra(weight: .value).until { $0 == 1 || $0 == 3 })
            #expect(path?.vertices == [0, 2, 3])
            let cost = graph.shortestDistance(from: 0, using: .dijkstra(weight: .value).withinCost(2).until { $0 == 1 || $0 == 3 })
            #expect(cost == nil)
        }

        @Test func signedWeightsUseFinalDistances() {
            let graph = WeightedGraph<Int, Int> {
                (0, 1, 1)
                (0, 2, 3)
                (2, 3, -4)
            }
            let path = graph.shortestPath(from: 0, using: .bellmanFord(weight: .value).until { $0 == 1 || $0 == 3 })
            #expect(path?.vertices == [0, 2, 3])
        }

        @Test func equalCostGoalsIncludeZeroCostContinuations() {
            let graph = WeightedGraph<Int, UInt> {
                (0, 1, 1)
                (1, 2, 0)
                (0, 3, 2)
            }
            let routes = graph.allShortestPaths(from: 0, using: .dijkstra(weight: .value).recordingAllPredecessors().until { $0 != 0 })
            let explicit = graph.lazy.allShortestPaths(
                from: 0,
                to: 3,
                using: .dijkstra(weight: .value).recordingAllPredecessors().until { $0 != 0 }
            )
            #expect(explicit.map(\.vertices) == [[0, 3]])
            #expect(Set(routes.map(\.vertices)) == [[0, 1], [0, 1, 2]])
        }
    #endif
}
