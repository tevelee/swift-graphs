import Graphs
import Testing

struct RowGoalTests {
    private typealias Network = WeightedGraph<Int, Int>

    // A client strategy can finalize one branch before inspecting a cheaper branch.
    // Use the protocol defaults to answer path and distance queries from its row.
    private struct SavedStrategy<G: IncidenceGraph & VertexListGraph>: SingleSourceShortestPathAlgorithm, ShortestPathUntilAlgorithm, ShortestDistanceAlgorithm
    where G.VertexDescriptor == Int {
        typealias Graph = G
        typealias Event = Never
        typealias Weight = Int
        typealias Distance = Int
        let row: SingleSourceShortestPaths<Int, Graph.EdgeDescriptor, Int>

        var didSearch: () -> Void = {}

        func shortestPaths(
            from source: Int,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> SingleSourceShortestPaths<Int, Graph.EdgeDescriptor, Int> {
            didSearch()
            return row
        }
    }

    @Test func aFinalDistanceDoesNotProveTheClosestGoal() throws {
        let graph = Network {
            (0, 1, 5)
            (0, 2, -1)
        }
        let first = try #require(graph.outgoingEdges(of: 0).first { graph.destination(of: $0) == 1 })
        let second = try #require(graph.outgoingEdges(of: 0).first { graph.destination(of: $0) == 2 })
        let partial = SavedStrategy<Network>(
            row: .init(
                source: 0,
                distances: [0: .finite(0), 1: .finite(5), 2: .infinite],
                predecessors: [1: first],
                hasNegativeCycle: false,
                isComplete: false
            )
        )
        let complete = SavedStrategy<Network>(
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
        #expect(BoundPaths(graph: graph, paths: partial.row).closestVertex(where: goal) == 1)
        #expect(BoundPaths(graph: graph, paths: partial.row).shortestDistance(where: goal) == 5)
        #expect(BoundPaths(graph: graph, paths: partial.row).shortestPath(where: goal)?.edges == [first])
        #expect(graph.shortestDistance(from: 0, until: goal, using: partial) == nil)
        #expect(graph.shortestPath(from: 0, until: goal, using: partial) == nil)
        #expect(graph.shortestDistance(from: 0, until: goal, using: complete) == -1)
        #expect(graph.shortestPath(from: 0, until: goal, using: complete)?.edges == [second])
    }

    @Test func boundGoalQueriesOnlyReadFiniteLabels() {
        final class CountingGraph: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var reads = 0

            func outgoingEdges(of vertex: Int) -> [Int] {
                reads += 1
                return vertex == 0 ? [1, 2] : []
            }

            func source(of edge: Int) -> Int? {
                reads += 1
                return 0
            }

            func destination(of edge: Int) -> Int? {
                reads += 1
                return edge
            }
        }

        let graph = CountingGraph()
        let row = SingleSourceShortestPaths<Int, Int, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(2), 2: .finite(-1), 3: .infinite],
            predecessors: [1: 1, 2: 2],
            hasNegativeCycle: false
        )
        let routes = BoundPaths(graph: graph, paths: row)
        var visited: [Int] = []
        func accept(_ vertex: Int) -> Bool {
            visited.append(vertex)
            return true
        }
        #expect(routes.closestVertex(where: accept) == 2)
        #expect(visited.sorted() == [0, 1, 2])
        #expect(routes.shortestDistance { $0 != 0 } == -1)
        #expect(routes.closestVertex { $0 == 3 } == nil)
        #expect(routes.shortestDistance { $0 == 3 } == nil)
        let invalid = SingleSourceShortestPaths<Int, Int, Int>(distances: row.distances, predecessors: [:], hasNegativeCycle: true)
        visited = []
        #expect(BoundPaths(graph: graph, paths: invalid).closestVertex(where: accept) == nil)
        #expect(BoundPaths(graph: graph, paths: invalid).shortestDistance(where: accept) == nil)
        #expect(visited.isEmpty)
        #expect(graph.reads == 0)
    }

    enum Query: CaseIterable, Sendable {
        case path, distance, bound, boundVertex, boundDistance
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            case bellmanFord, spfa
        #endif
    }

    @Test(arguments: Query.allCases, [1, 4])
    func cancellingAGoalPredicateStopsTheScan(_ query: Query, after limit: Int) async {
        await Task {
            let graph = Network {
                (0, 1, 1)
                (1, 2, -1)
                (2, 3, 1)
            }
            let row = graph.shortestPaths(from: 0, using: .bfs()).unbound
            var calls = 0
            let goal = { (_: Int) in
                calls += 1
                if calls == limit { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }
            let result: Void? = try? graph.withTaskCancellation { view in
                let saved = SavedStrategy<CancellableGraphView<Network>>(row: row)
                switch query {
                    case .path:
                        #expect(view.shortestPath(from: 0, until: goal, using: saved) == nil)
                    case .distance:
                        #expect(view.shortestDistance(from: 0, until: goal, using: saved) == nil)
                    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                        case .bellmanFord:
                            let strategy = BellmanFord<CancellableGraphView<Network>, Int>(weight: view.costFromBase(.value))
                            #expect(view.shortestPath(from: 0, until: goal, using: strategy) == nil)
                        case .spfa:
                            let strategy = SPFA<CancellableGraphView<Network>, Int>(weight: view.costFromBase(.value))
                            #expect(view.shortestDistance(from: 0, until: goal, using: strategy) == nil)
                    #endif
                    case .boundVertex:
                        #expect(BoundPaths(graph: view, paths: row).closestVertex(where: goal) == nil)
                    case .boundDistance:
                        #expect(BoundPaths(graph: view, paths: row).shortestDistance(where: goal) == nil)
                    case .bound:
                        #expect(BoundPaths(graph: view, paths: row).shortestPath(where: goal) == nil)
                }
            }
            #expect(result == nil)
            #expect(calls == limit)

            let plain = SavedStrategy<Network>(row: row)
            #expect(graph.shortestDistance(from: 0, until: { $0 > 0 }, using: plain) == 1)
            #expect(graph.shortestPath(from: 0, until: { $0 > 0 }, using: plain)?.vertices == [0, 1])
        }.value
    }

    @Test func cancellingASecondMatchSkipsTheCostComparison() async {
        struct Weight: Comparable, AdditiveArithmetic {
            let value: Int
            static let zero = Self(value: 0)
            static func + (lhs: Self, rhs: Self) -> Self { Self(value: lhs.value + rhs.value) }
            static func - (lhs: Self, rhs: Self) -> Self { Self(value: lhs.value - rhs.value) }
            static func < (lhs: Self, rhs: Self) -> Bool {
                #expect(!Task.isCancelled)
                return lhs.value < rhs.value
            }
        }

        await Task {
            let graph = Network { (0, 1, 1) }
            let row = SingleSourceShortestPaths<Int, Network.EdgeDescriptor, Weight>(
                distances: [0: .finite(.zero), 1: .finite(Weight(value: 1))],
                predecessors: [:],
                hasNegativeCycle: false
            )
            var calls = 0
            let result: Void? = try? graph.withTaskCancellation { view in
                let nearest = BoundPaths(graph: view, paths: row).closestVertex { _ in
                    calls += 1
                    if calls == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                    return true
                }
                #expect(nearest == nil)
            }
            #expect(result == nil)
            #expect(calls == 2)
        }.value
    }

    @Test func cancelledProjectionsNeverAskForARow() async {
        await Task {
            let graph = Network { (0, 1, 1) }
            let row = graph.shortestPaths(from: 0, using: .bfs()).unbound
            var searches = 0
            let result: Void? = try? graph.withTaskCancellation { view in
                let saved = SavedStrategy<CancellableGraphView<Network>>(row: row, didSearch: { searches += 1 })
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(view.shortestDistance(from: 0, until: { _ in true }, using: saved) == nil)
                #expect(view.shortestPath(from: 0, until: { _ in true }, using: saved) == nil)
                #expect(view.shortestDistances(from: 0, using: saved.distancesOnly()).isEmpty)
            }
            #expect(result == nil)
            #expect(searches == 0)
        }.value
    }
}
