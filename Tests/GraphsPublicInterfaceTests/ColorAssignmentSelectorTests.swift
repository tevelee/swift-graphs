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

@Test func bipartitionColorsMatchBothSides() throws {
    let graph = InlineGraph(edges: [(0, 1), (2, 1), (2, 1), (4, 3)])
    var breadth: [Int: Int] = [:]
    var depth: [Int: Int] = [:]
    let bfs = try #require(graph.bipartition(using: .bfs().observing(.colorAssigned) { breadth[$0.vertex] = $0.color }))
    let dfs = try #require(graph.bipartition(using: .dfs().observing(.colorAssigned) { depth[$0.vertex] = $0.color }))

    for (colors, sides) in [(breadth, bfs), (depth, dfs)] {
        #expect(colors.count == 5)
        #expect(Set(colors.filter { $0.value == 1 }.keys) == Set(sides.left))
        #expect(Set(colors.filter { $0.value == 2 }.keys) == Set(sides.right))
    }
}

@Test func inferredBipartitionColorsMatchExplicitAssignmentsThroughAConflict() {
    typealias Check = DepthFirstBipartiteProperty<InlineGraph<Int, SimpleEdge<Int>>>
    let triangle = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
    var inferred: [(vertex: Int, color: Int)] = []
    var explicit: [Check.ColorAssignment] = []
    let valid = triangle.isBipartite(
        using: Check()
            .observing(.colorAssigned) { inferred.append($0) }
            .observing(Check.EventCases.colorAssigned) { explicit.append($0) }
    )
    #expect(!valid)
    #expect(!explicit.isEmpty)
    #expect(inferred.map(\.vertex) == explicit.map(\.vertex))
    #expect(inferred.map(\.color) == explicit.map(\.color))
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
