import Graphs
import Testing

struct GoalDistanceTests {
    private struct Stop { let name: String }

    private struct Timetable: IncidenceGraph {
        typealias VertexDescriptor = Stop
        typealias EdgeDescriptor = Int

        func outgoingEdges(of vertex: Stop) -> [Int] { [] }
        func outDegree(of vertex: Stop) -> Int { 0 }
        func source(of edge: Int) -> Stop? { nil }
        func destination(of edge: Int) -> Stop? { nil }
    }

    private struct StartingStop: ShortestDistanceAlgorithm {
        typealias Graph = Timetable
        typealias Event = String

        func shortestDistance(from source: Stop, until isGoal: (Stop) -> Bool, in graph: Timetable, observation: AlgorithmObservation<String>?) -> Int? {
            observation?.receive(source.name)
            return isGoal(source) ? 0 : nil
        }
    }

    @Test func aCustomGoalStrategyCanUseVerticesWithoutEquality() {
        var seen: [String] = []
        let cost = Timetable().shortestDistance(
            from: Stop(name: "Main"),
            until: { $0.name == "Main" },
            using: StartingStop().observing { seen.append($0) }
        )
        #expect(cost == 0)
        #expect(seen == ["Main"])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func dijkstraStopsOnTheCheapestMatchingVisit() {
            let rides = InlineGraph(edges: [("A", "C"), ("A", "B"), ("B", "C"), ("A", "far"), ("far", "beyond")])
            let fare = CostDefinition<InlineGraph<String, SimpleEdge<String>>, Int>.edge { edge in
                if edge.destination == "far" { return 100 }
                return edge.source == "A" && edge.destination == "C" ? 9 : 1
            }
            var examined: [String] = []
            let price = rides.shortestDistance(
                from: "A",
                until: { $0 == "far" || $0 == "C" },
                using: .dijkstra(weight: .nonnegative(fare)).observing(.vertexExamined) { examined.append($0) }
            )
            #expect(price == 2)
            #expect(examined == ["A", "B", "C"])
            #expect(rides.shortestDistance(from: "C", to: "A", using: .dijkstra(weight: .nonnegative(fare))) == nil)
            #expect(rides.shortestDistance(from: "A", to: "A", using: .dijkstra(weight: .nonnegative(fare))) == 0)
        }

        @Test func aStarReturnsTheTravelCostAndForwardsObservations() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            var examined: [Int] = []
            let distance = graph.shortestDistance(
                from: 0,
                to: 2,
                using: .aStar(weight: .nonnegative(.uniform(3)), heuristic: .init { vertex, _ in 2 - vertex })
                    .observing(.vertexExamined) { examined.append($0) }
            )
            let customScore = graph.shortestDistance(
                from: 0,
                to: 2,
                using: .aStar(weight: .nonnegative(.uniform(3)), heuristic: .init { _, _ in 0 }, calculateTotalCost: { cost, estimate in 2 * cost + estimate })
            )
            #expect(customScore == 6)
            #expect(distance == 6)
            #expect(examined == [0, 1, 2])
            #expect(
                graph.shortestDistance(from: 2, until: { $0 == 0 }, using: .aStar(weight: .nonnegative(.uniform(3)), heuristic: .init { _, _ in 0 })) == nil
            )
        }
    #endif
}
