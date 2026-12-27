import Graphs
import Testing

struct VertexFinishedEventTests {
    private typealias Roads = WeightedGraph<Int, UInt>
    private let roads = Roads(edges: [(0, 1, 1), (1, 2, 1)])

    @Test func traversalOrderDependsOnTheStrategy() {
        var order: [Int] = []
        _ = roads.traverse(from: 0, using: .bfs().observing(.vertexFinished) { order.append($0) })
        #expect(order == [0, 1, 2])
        order.removeAll()
        _ = roads.traverse(from: 0, using: .dfs().observing(.vertexFinished) { order.append($0) })
        #expect(order == [2, 1, 0])
    }

    @Test func anOptionalVertexIsDistinctFromAnUnrelatedEvent() {
        typealias Line = InlineGraph<Int?, SimpleEdge<Int?>>
        let graph = Line(edges: [(nil, 1)])
        var finished: [Int?] = []
        _ = graph.traverse(from: nil, using: .bfs().observing(.vertexFinished) { finished.append($0) })
        #expect(finished == [nil, 1])
    }

    @Test func clientEventsCanProjectFinishedVertices() {
        enum Step: VertexFinishedEvent {
            case entered(String)
            case left(String)

            static func finishedVertex(from event: Self) -> String? {
                guard case .left(let name) = event else { return nil }
                return name
            }
        }
        struct Walk: AlgorithmObserving { typealias Event = Step }
        var finished: [String] = []
        let walk = Walk().observing(.vertexFinished) { finished.append($0) }
        walk.withObservation(nil) { _, handler in
            handler.receive(.entered("A"))
            handler.receive(.left("B"))
        }
        #expect(finished == ["B"])
    }

    private func check<S: AlgorithmObserving>(
        _ strategy: S,
        passes: Int = 1,
        _ run: (ObservedAlgorithm<S>) -> Void
    ) where S.Event: VertexFinishedEvent, S.Event.FinishedVertex == Int {
        var finished: [Int] = []
        run(strategy.observing(.vertexFinished) { finished.append($0) })
        #expect(finished.sorted() == [0, 1, 2].flatMap { Array(repeating: $0, count: passes) })
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func connectivityStrategiesSupportTheSharedSelector() {
            check(Kahn<Roads>()) { _ = roads.topologicalSort(using: $0) }
            check(DepthFirstTopologicalSort<Roads>()) { _ = roads.topologicalSort(using: $0) }
            check(TarjanStronglyConnectedComponents<Roads>()) { _ = roads.stronglyConnectedComponents(using: $0) }
            check(Kosaraju<Roads>(), passes: 2) { _ = roads.stronglyConnectedComponents(using: $0) }
            check(TarjanArticulationPoints<Roads>()) { _ = roads.articulationPoints(using: $0) }
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightedSearchesSupportTheSharedSelector() {
            check(Dijkstra<Roads, UInt>(weight: .value)) { _ = roads.shortestPath(from: 0, to: 2, using: $0) }
            let search = AStar<Roads, UInt, UInt, UInt>(weight: .value, heuristic: .uniform(0), calculateTotalCost: +)
            check(search) { _ = roads.shortestPath(from: 0, to: 2, using: $0) }
            check(BacktrackingDijkstra<Roads, UInt>(weight: .value)) { _ = roads.allShortestPaths(from: 0, to: 2, using: $0) }
        }
    #endif
}
