import Graphs
import Testing

struct RowGoalTests {
    private typealias Network = WeightedGraph<Int, Int>

    // A client strategy can finalize one branch before inspecting a cheaper branch.
    // Use the protocol defaults to answer path and distance queries from its row.
    private struct SavedStrategy: SingleSourceShortestPathAlgorithm, ShortestPathUntilAlgorithm, ShortestDistanceAlgorithm {
        typealias Graph = Network
        typealias Event = Never
        typealias Weight = Int
        typealias Distance = Int
        let row: SingleSourceShortestPaths<Int, Graph.EdgeDescriptor, Int>

        func shortestPaths(
            from source: Int,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> SingleSourceShortestPaths<Int, Graph.EdgeDescriptor, Int> {
            row
        }
    }

    @Test func aFinalDistanceDoesNotProveTheClosestGoal() throws {
        let graph = Network {
            (0, 1, 5)
            (0, 2, -1)
        }
        let first = try #require(graph.outgoingEdges(of: 0).first { graph.destination(of: $0) == 1 })
        let second = try #require(graph.outgoingEdges(of: 0).first { graph.destination(of: $0) == 2 })
        let partial = SavedStrategy(
            row: .init(
                source: 0,
                distances: [0: .finite(0), 1: .finite(5), 2: .infinite],
                predecessors: [1: first],
                hasNegativeCycle: false,
                isComplete: false
            )
        )
        let complete = SavedStrategy(
            row: .init(
                source: 0,
                distances: [0: .finite(0), 1: .finite(5), 2: .finite(-1)],
                predecessors: [1: first, 2: second],
                hasNegativeCycle: false
            )
        )
        let goal = { (vertex: Int) in vertex != 0 }
        #expect(partial.row.path(to: 1, in: graph)?.edges == [first])
        #expect(partial.row.closestVertex(where: goal) == 1)
        #expect(partial.row.shortestDistance(where: goal) == 5)
        #expect(partial.row.bound(to: graph).shortestPath(where: goal)?.edges == [first])
        #expect(graph.shortestDistance(from: 0, until: goal, using: partial) == nil)
        #expect(graph.shortestPath(from: 0, until: goal, using: partial) == nil)
        #expect(graph.shortestDistance(from: 0, until: goal, using: complete) == -1)
        #expect(graph.shortestPath(from: 0, until: goal, using: complete)?.edges == [second])
    }
}
