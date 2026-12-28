import Graphs
import Testing

struct ContextualEventTests {
    @Test func chainedSelectorsUseTheSameEventStream() {
        let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 1), (0, 2, 1), (1, 2, 1)])
        var examined: [Int] = []
        var reached: [Int?] = []
        var saved: [Int?] = []
        let treeEdge = BreadthFirstSearch<WeightedGraph<Int, UInt>>.EventCases.treeEdgeTraversed
        _ = graph.traverse(
            from: 0,
            using: .bfs()
                .observing(.vertexExamined) { examined.append($0) }
                .observing(.cases().treeEdgeTraversed) { reached.append(graph.destination(of: $0)) }
                .observing(treeEdge) { saved.append(graph.destination(of: $0)) }
        )
        #expect(examined == [0, 1, 2])
        #expect(reached == [1, 2])
        #expect(saved == reached)
    }

    @Test func orbitStrategiesExposeTheCycleAndDiscoveredVertices() {
        func check<A: OrbitAlgorithm>(_ strategy: A) where A.Vertex == Int, A.Event == OrbitEvent<Int> {
            var path: [Int] = []
            var cycles: [[Int]] = []
            let observed =
                strategy
                .observing(.cases().vertexDiscovered) { path.append($0) }
                .observing(.cases().cycleDetected) { cycles.append([$0.start, $0.period]) }
            _ = Orbit(from: 0, using: observed) { [1, 2, 1][$0] }
            #expect(path == [0, 1, 2])
            #expect(cycles == [[1, 2]])
        }
        check(.firstVisit())
        check(.floyd())
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func routeSearchExposesEachExamination() {
            let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 3)])
            var visited: [Int] = []
            _ = graph.shortestPath(from: 0, to: 1, using: .bidirectionalBFS().observing(.cases().vertexExamined) { visited.append($0) })
            #expect(!visited.isEmpty)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func spanningForestExposesSelectedEdges() {
            let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 3)])
            var costs: [UInt] = []
            _ = graph.minimumSpanningForest(using: .kruskal(weight: .value).observing(.cases().edgeAdded) { costs.append($0.weight) })
            #expect(costs == [3])
        }
    #endif

    private enum Progress: HasEventCases {
        case step(Int)
        case done

        enum Cases {
            static var step: AlgorithmEventCase<Progress, Int> {
                .init {
                    guard case .step(let number) = $0 else { return nil }
                    return number
                }
            }

            static var done: AlgorithmEventCase<Progress, Void> {
                .init {
                    guard case .done = $0 else { return nil }
                    return ()
                }
            }
        }
    }

    private struct Counter: AlgorithmObserving {
        typealias Event = Progress
    }

    @Test func customEventsSupportPayloadsAndSignals() {
        var received: [Int] = []
        let counter = Counter()
            .observing(.cases().step) { received.append($0) }
            .observing(.cases().done) { received.append(0) }
        counter.withObservation(nil) { inner, outer in
            inner.withObservation(outer) { _, observation in
                observation.receive(.step(7))
                observation.receive(.done)
            }
        }
        #expect(received == [7, 0])
    }
}
