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

    @Test func aColoringWithNamedColorsCrossesTasks() async {
        let coloring = GraphColoring(vertexColors: ["A": NamedColor.red, "B": .green], isProper: true)
        let color = await inAnotherTask(coloring) { $0.color(for: "B") }
        #expect(color == .green)
    }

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
