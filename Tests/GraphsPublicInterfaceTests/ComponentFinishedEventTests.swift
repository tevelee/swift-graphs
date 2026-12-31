import Graphs
import Testing

struct ComponentFinishedEventTests {
    private func recording<S: AlgorithmObserving>(
        _ strategy: S,
        _ receive: @escaping ([S.Event.ComponentVertex]) -> Void
    ) -> ObservedAlgorithm<S> where S.Event: ComponentFinishedEvent {
        strategy.observing(.componentFinished, receive)
    }

    @Test func clientEventsCanReportCompletedGroups() {
        enum Step: ComponentFinishedEvent {
            case started
            case found([String])

            static func finishedComponent(from event: Self) -> [String]? {
                guard case .found(let vertices) = event else { return nil }
                return vertices
            }
        }
        struct Search: AlgorithmObserving { typealias Event = Step }
        var groups: [[String]] = []
        let observed = recording(Search()) { groups.append($0) }
        observed.withObservation(nil) { _, handler in
            handler.receive(.started)
            handler.receive(.found(["A", "B"]))
        }
        #expect(groups == [["A", "B"]])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func eachStrategyReportsItsOwnComponentsInOrder() {
            typealias Roads = WeightedGraph<Int, UInt>
            let roads = Roads(edges: [(0, 1, 1), (1, 0, 1), (1, 2, 1), (3, 4, 1)])
            var groups: [[Int]] = []
            let record = { (vertices: [Int]) in groups.append(vertices) }

            let dfs = roads.components.weak(using: .dfs().observing(.componentFinished, record))
            #expect(groups == dfs.components)
            #expect(groups.count == 2)

            groups.removeAll()
            let sets = roads.components.weak(using: recording(UnionFindConnectedComponents<Roads>(), record))
            #expect(groups == sets.components)
            #expect(groups.count == 2)

            groups.removeAll()
            let tarjan = roads.components.strong(using: .tarjan().observing(.componentFinished, record))
            #expect(groups == tarjan.components)
            #expect(groups.count == 4)

            groups.removeAll()
            let kosaraju = roads.components.strong(using: recording(Kosaraju<Roads>(), record))
            #expect(groups == kosaraju.components)
            #expect(groups.count == 4)
        }
    #endif
}
