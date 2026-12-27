import Graphs
import Testing

/// A graph or a result can be handed to another task when its vertices, edges and costs can.
struct SendableResultsTests {
    private func inAnotherTask<Value: Sendable, Answer: Sendable>(
        _ value: Value,
        _ read: @escaping @Sendable (Value) -> Answer
    ) async -> Answer {
        await Task.detached { read(value) }.value
    }

    // The property values of a graph are Sendable from Swift 6.2.
    #if compiler(>=6.2)
        @Test func anAdjacencyMatrixCrossesTasks() async {
            var matrix = AdjacencyMatrix()
            let first = matrix.addVertex()
            let second = matrix.addVertex()
            matrix.addEdge(from: first, to: second)
            let isConnected = await inAnotherTask(matrix) { $0.edge(from: first, to: second) != nil }
            #expect(isConnected)
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
            @Test func aBipartiteListCrossesTasks() async {
                var jobs = BipartiteAdjacencyList()
                let worker = jobs.addVertex(to: .left)
                let task = jobs.addVertex(to: .right)
                jobs.addEdge(from: worker, to: task)
                let partition = await inAnotherTask(jobs) { $0.partition(of: task) }
                #expect(partition == .right)
            }
        #endif
    #endif

    @Test func aBipartiteViewKeepsItsValidatedSidesAcrossTasks() async throws {
        let shifts = InlineGraph(edges: [("Ada", "early"), ("Ben", "early"), ("Ben", "late")])
        var workers: Set<String> = ["Ada", "Ben"]
        let view = try #require(shifts.bipartiteView { workers.contains($0) ? .left : .right })
        workers.removeAll()

        let sides = await inAnotherTask(view) { (Array($0.leftPartition()), Array($0.rightPartition())) }
        #expect(sides.0 == ["Ada", "Ben"])
        #expect(sides.1 == ["early", "late"])
        #expect(view.partition(of: "Ben") == .left)
    }

    @Test func boundPathsKeepTheirOriginalGraphAcrossTasks() async {
        let routes = InlineGraph(edges: [(0, 1), (1, 2), (3, 3)])
        let saved = routes.shortestPaths(from: 0)
        let bound = saved.bound(to: routes)
        let trip = await inAnotherTask(bound) { $0.path(to: 2) }
        #expect(trip?.edges == saved.path(to: 2, in: routes)?.edges)
        #expect(trip?.vertices == [0, 1, 2])
        #expect(bound.distance(to: 2) == .finite(2))
        #expect(bound.path(to: 3) == nil)
    }

    @Test func aMinimumCostFlowCrossesTasksWithoutItsVertices() async {
        final class Station: Hashable {
            static func == (lhs: Station, rhs: Station) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
        }

        let flow = MinimumCostFlowResult<Station, Int, Int>(
            flowValue: 3,
            totalCost: 15,
            edgeFlows: [7: 3],
            isFeasible: false
        )
        let received = await inAnotherTask(flow) { $0 }
        #expect(received.flowValue == 3)
        #expect(received.totalCost == 15)
        #expect(received.flow(through: 7) == 3)
        #expect(received.flow(through: 8) == 0)
        #expect(!received.isFeasible)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func aResidualNetworkCrossesTasks() async {
            let pipes = WeightedGraph<Int, Int> {
                (0, 1, 5)
                (1, 2, 3)
            }
            let flow = pipes.maximumFlow(from: 0, to: 2, capacity: .value)
            let residual = flow.residualGraph(in: pipes)
            let arcs = await inAnotherTask(residual) { network in
                network.edges(from: 1, to: 0).map { network[$0] }
            }
            #expect(arcs.map(\.original) == Array(pipes.outgoingEdges(of: 0)))
            #expect(arcs.map(\.capacity) == [3])
            #expect(arcs.map(\.isReverse) == [true])
            #expect(residual.edges(from: 0, to: 1).map { residual[$0].capacity } == [2])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func centralityEventsAndSnapshotsCrossTasks() async {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)

            typealias Rank = PageRank<AdjacencyList>
            typealias Eigen = EigenvectorCentrality<AdjacencyList>
            var ranks: [Rank.Event] = []
            var scores: [Eigen.Event] = []
            let rank = graph.centrality(using: Rank().observing { ranks.append($0) })
            let score = graph.centrality(using: Eigen().observing { scores.append($0) })

            let rankSteps = await inAnotherTask(ranks) {
                $0.compactMap { event -> Rank.IterationSnapshot? in
                    guard case .iterationFinished(let step) = event else { return nil }
                    return step
                }
            }
            let scoreSteps = await inAnotherTask(scores) {
                $0.compactMap { event -> Eigen.IterationSnapshot? in
                    guard case .iterationFinished(let step) = event else { return nil }
                    return step
                }
            }
            #expect(rankSteps.last?.values == rank.values)
            #expect(scoreSteps.last?.values == score.values)
        }
    #endif

    @Test func aColoringWithNamedColorsCrossesTasks() async {
        let coloring = GraphColoring(vertexColors: ["A": NamedColor.red, "B": .green], isProper: true)
        let color = await inAnotherTask(coloring) { $0.color(for: "B") }
        #expect(color == .green)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func aSettledVisitCrossesTasksWithoutTheGraph() async throws {
            let graph = LazyIncidenceGraph { (vertex: Int) in vertex < 2 ? [vertex + 1] : [] }
            let visits = graph.search(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1)))
            let visit = try #require(visits.first { $0.currentVertex == 2 })
            let saved = await inAnotherTask(visit) { $0 }
            #expect(saved.origin == 0 && saved.currentVertex == 2)
            #expect(saved.settledDistance == 2)
            #expect(saved.settledPredecessor == SimpleEdge(source: 1, destination: 2))
        }

        @Test func aProposedTurnCrossesTasksWithoutTheRule() async throws {
            let graph = LazyIncidenceGraph { (vertex: Int) in vertex < 2 ? [vertex + 1] : [] }
            var turns: [PathExtension<Int, SimpleEdge<Int>>] = []
            let paths = graph.allPaths(
                from: 0,
                to: 2,
                using: .dfs().allowingTraversal { step in
                    turns.append(step)
                    return true
                }
            )
            #expect(Array(paths).count == 1)
            let turn = try #require(turns.last)
            let saved = await inAnotherTask(turn) { $0 }
            #expect(saved.from == 1 && saved.to == 2 && saved.depth == 2)
            #expect(saved.previousEdge == SimpleEdge(source: 0, destination: 1))
            #expect(saved.edge == SimpleEdge(source: 1, destination: 2))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
        private let path = GraphPath(source: 1, destination: 2, vertices: [1, 2], edges: ["1-2"])

        @Test func aParetoRouteCrossesTasks() async {
            let costs = await inAnotherTask(ParetoRoute(path: path, costs: [3, 4])) { $0.costs }
            #expect(costs == [3, 4])
        }

        @Test func aPathSolutionCrossesTasks() async {
            let isOptimal = await inAnotherTask(PathSolution(path: path, cost: 3, bound: 1)) { $0.isOptimal }
            #expect(isOptimal)
        }
    #endif
}
