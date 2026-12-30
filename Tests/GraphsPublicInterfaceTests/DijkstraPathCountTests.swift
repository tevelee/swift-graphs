import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    struct DijkstraPathCountTests {
        @Test func concreteFactoryReferencesStillSelectTheExplicitWeight() {
            typealias Strategy = BacktrackingDijkstra<WeightedGraph<Int, UInt>, UInt>
            let make = Strategy.backtrackingDijkstra
            let explicit = Strategy.backtrackingDijkstra(weight: .value)
            let stored = Strategy.backtrackingDijkstra()
            let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 1)])
            for strategy in [make(.value), explicit, stored] {
                #expect(graph.shortestPathCount(from: 0, to: 1, using: strategy) == 1)
            }
        }

        @Test func aStoredStrategyCountsMinimumCostInsteadOfHops() {
            let roads = WeightedGraph<String, UInt>(edges: [
                ("East", "Bridge", 1), ("Bridge", "Park", 2),
                ("East", "Park", 3), ("Park", "School", 1),
            ])
            let fastest = roads.searchStrategy(.dijkstra())
            #expect(roads.shortestPathCount(from: "East", to: "School") == 1)
            #expect(roads.shortestPathCount(from: "East", to: "School", using: fastest.recordingAllPredecessors()) == 2)
            #expect(roads.shortestPathCount(from: "East", to: "School", using: .backtrackingDijkstra()) == 2)
            #expect(roads.shortestPathCount(from: "East", to: "School", using: fastest.excluding(["Bridge"]).recordingAllPredecessors()) == 1)
            #expect(roads.shortestPathCount(from: "School", to: "East", using: .backtrackingDijkstra(weight: .value)) == 0)
            #expect(roads.shortestPathCount(from: "East", to: "East", using: .backtrackingDijkstra()) == 1)
        }

        @Test func aLateTieRequiresTheWholeGoalLevel() {
            let roads = WeightedGraph<Int, UInt>(edges: [(0, 1, 2), (0, 2, 2), (2, 1, 0), (1, 2, 0), (0, 1, 2), (0, 3, 5)])
            let base = Dijkstra<WeightedGraph<Int, UInt>, UInt>(weight: .value)
            let limited = base.stoppingAfterExpanding(2).recordingAllPredecessors()
            #expect(roads.shortestPathCount(from: 0, to: 1, using: limited) == nil)
            var visited: [Int] = []
            let observed = base.stoppingAfterExpanding(3).recordingAllPredecessors().observing { event in
                if case .vertexExamined(let vertex) = event { visited.append(vertex) }
                if case .pathFound = event { Issue.record("Counting reconstructed a path") }
            }
            #expect(roads.shortestPathCount(from: 0, to: 1, using: observed) == 3)
            #expect(visited.sorted() == [0, 1, 2])
        }

        private struct Link {
            let from: Int
            let to: Int
        }

        private final class Line: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Link
            var opened: [Int] = []
            var reads = 0

            func source(of edge: Link) -> Int? {
                reads += 1
                return edge.from
            }
            func destination(of edge: Link) -> Int? { edge.to }
            func outgoingEdges(of vertex: Int) -> [Link] {
                opened.append(vertex)
                return vertex < 41 ? Array(repeating: Link(from: vertex, to: vertex + 1), count: 2) : []
            }
        }

        @Test func aTrillionRoutesUseOneScanAndSharedTotals() {
            let graph = Line()
            let count = graph.shortestPathCount(from: 0, to: 40, as: UInt64.self, using: .backtrackingDijkstra(weight: .unit))
            #expect(count == 1 << 40)
            #expect(graph.opened == Array(0 ... 40))
            #expect(graph.reads == 80)
            #expect(Line().shortestPathCount(from: 0, to: 8, as: UInt8.self, using: .backtrackingDijkstra(weight: .unit)) == nil)
        }

        @Test func cancellationOnTheFinalVertexDiscardsTheCount() async throws {
            try await Task {
                let graph = Line()
                let view = try graph.withTaskCancellation { $0 }
                let goal = BacktrackingDijkstra<CancellableGraphView<Line>, UInt>(weight: .uniform(1)).observing { event in
                    if case .vertexFinished(1) = event { withUnsafeCurrentTask { $0?.cancel() } }
                }
                #expect(view.shortestPathCount(from: 0, to: 1, using: goal) == nil)
                #expect(graph.reads == 0)
            }.value
        }
    }
#endif
