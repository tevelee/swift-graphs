import Graphs
import Testing

private enum PaintEvent: ColorAssignedEvent {
    case start
    case painted(String, Int)

    static func colorAssignment(from event: Self) -> (vertex: String, color: Int)? {
        guard case .painted(let vertex, let color) = event else { return nil }
        return (vertex, color)
    }
}

@Test func customEventsSelectOnlyColorAssignments() {
    var painted: [String: Int] = [:]
    struct Paint: AlgorithmObserving { typealias Event = PaintEvent }
    let strategy = Paint().observing(.colorAssigned) { painted[$0.vertex] = $0.color }
    strategy.withObservation(nil) { _, observation in
        observation.receive(.start)
        observation.receive(.painted("A", 0))
    }
    #expect(painted == ["A": 0])
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    @Test func colorAssignmentsFollowTheStrategyThroughObservation() {
        let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 1), (1, 2, 1)])
        func check<A: ColoringAlgorithm<WeightedGraph<Int, UInt>, Int>>(
            _ strategy: A
        ) where A.Event: ColorAssignedEvent, A.Event.ColoredVertex == Int, A.Event.AssignedColor == Int {
            var painted: [Int: Int] = [:]
            let result = graph.coloring(
                using: strategy.observing(.colorAssigned) { assignment in
                    #expect(painted[assignment.vertex] == nil)
                    painted[assignment.vertex] = assignment.color
                }
            )
            #expect(painted.count == 3)
            #expect(result.vertexColors == painted)
        }
        check(.greedy())
        check(.dsatur())
        check(.welshPowell())
        check(.greedy().ordered(using: .largestDegreeFirst()))
    }

    @Test func inferredAndExplicitSelectorsAgreeWithALimitedPalette() {
        typealias Paint = DSatur<InlineGraph<Int, SimpleEdge<Int>>, NamedColor>
        let graph = InlineGraph(edges: (0 ..< 5).flatMap { a in (0 ..< a).map { b in (a, b) } })
        var inferred: [Int] = []
        var explicit: [Int] = []
        let result = graph.coloring(
            using: Paint()
                .observing(.colorAssigned) { inferred.append($0.vertex) }
                .observing(Paint.EventCases.colorAssigned) { explicit.append($0.vertex) }
        )
        #expect(!result.isProper)
        #expect(inferred.count == 4)
        #expect(inferred == explicit)
    }
#endif
