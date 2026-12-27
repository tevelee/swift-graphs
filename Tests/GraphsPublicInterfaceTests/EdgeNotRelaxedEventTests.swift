import Graphs
import Testing

struct EdgeNotRelaxedEventTests {
    @Test func optionalEdgesAreDistinctFromOtherEvents() {
        enum Step: EdgeNotRelaxedEvent {
            case improved
            case unchanged(Int?)

            static func unrelaxedEdge(from event: Self) -> Int?? {
                guard case .unchanged(let edge) = event else { return nil }
                return .some(edge)
            }
        }
        struct Search: AlgorithmObserving { typealias Event = Step }
        var edges: [Int?] = []
        let search = Search().observing(.edgeNotRelaxed) { edges.append($0) }
        search.withObservation(nil) { _, handler in
            handler.receive(.improved)
            handler.receive(.unchanged(nil))
            handler.receive(.unchanged(2))
        }
        #expect(edges == [nil, 2])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        private typealias Roads = WeightedGraph<Int, UInt>
        private let roads = Roads(edges: [(0, 0, 3), (0, 1, 1), (1, 2, 1), (2, 2, 4)])

        @Test func aCostLimitCanRejectOneEdgeAndStillReachItsDestination() {
            let graph = Roads(edges: [(0, 2, 5), (0, 1, 1), (1, 2, 1)])
            var shared: [UInt] = []
            var named: [UInt] = []
            let path = graph.shortestPath(
                from: 0,
                to: 2,
                using: .dijkstra(weight: .value).withinCost(2)
                    .observing(.edgeNotRelaxed) { shared.append(graph[$0]) }
                    .observing(Dijkstra<Roads, UInt>.EventCases.edgeNotRelaxed) { named.append(graph[$0]) }
            )
            #expect(shared == [5])
            #expect(named == shared)
            #expect(path?.vertices == [0, 1, 2])
        }

        @Test func aGenericObserverCanSelectUnrelaxedEdges() {
            func check<S: AlgorithmObserving>(_ strategy: S, run: (ObservedAlgorithm<S>) -> Void)
            where S.Event: EdgeNotRelaxedEvent, S.Event.UnrelaxedEdge == Roads.EdgeDescriptor {
                var weights: [UInt] = []
                run(strategy.observing(.edgeNotRelaxed) { weights.append(roads[$0]) })
                #expect(weights.contains(3))
            }
            check(Dijkstra<Roads, UInt>(weight: .value)) { _ = roads.shortestPath(from: 0, to: 2, using: $0) }
            let star = AStar<Roads, UInt, UInt, UInt>(weight: .value, heuristic: .uniform(0), calculateTotalCost: +)
            check(star) { _ = roads.shortestPath(from: 0, to: 2, using: $0) }
            check(BellmanFord<Roads, UInt>(weight: .value)) { _ = roads.shortestPath(from: 0, to: 2, using: $0) }
            check(SPFA<Roads, UInt>(weight: .value)) { _ = roads.shortestPath(from: 0, to: 2, using: $0) }
        }

        @Test func skippingSettledDestinationsDoesNotSynthesizeRejections() {
            var examined: [UInt] = []
            var unchanged: [UInt] = []
            let visits = roads.search(
                from: 0,
                using: .uniformCostSearch(weight: .value)
                    .observing(.edgeExamined) { examined.append(roads[$0]) }
                    .observing(.edgeNotRelaxed) { unchanged.append(roads[$0]) }
            )
            #expect(examined.isEmpty)
            #expect(visits.map(\.currentVertex) == [0, 1, 2])
            #expect(examined.sorted() == [1, 1, 3, 4])
            #expect(unchanged.isEmpty)
        }

        @Test func bidirectionalSearchPreservesTheSideOfEachEdge() {
            var forward: [UInt] = []
            var backward: [UInt] = []
            _ = roads.shortestPath(
                from: 0,
                to: 2,
                using: .bidirectionalDijkstra(weight: .value).observing(.edgeNotRelaxed) { step in
                    switch step.direction {
                        case .forward: forward.append(roads[step.edge])
                        case .backward: backward.append(roads[step.edge])
                    }
                }
            )
            #expect(forward == [3])
            #expect(backward == [4])
        }
    #endif
}
