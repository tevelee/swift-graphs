import Graphs
import Testing

private typealias Roads = KeyedGraph<String, Void, Int>

/// Strategies without closures can be shared between tasks. So can indexes, which keep the costs they read.
struct SendableStrategiesTests {
    private static let roads: Roads = {
        var roads = Roads()
        for (from, to, minutes) in [("A", "B", 4), ("B", "C", 3), ("A", "C", 9), ("C", "D", 1)] {
            roads.addEdge(from: from, to: to, value: minutes)
        }
        return roads
    }()

    /// Runs the same query in several tasks at once.
    private func inSeveralTasks<Answer: Sendable>(_ query: @escaping @Sendable () -> Answer) async -> [Answer] {
        await withTaskGroup(of: Answer.self) { group in
            for _ in 0 ..< 8 { group.addTask { query() } }
            return await group.reduce(into: []) { $0.append($1) }
        }
    }

    private func requireSendable(_: some Sendable) {}

    @Test func coreStrategiesCrossTasks() {
        requireSendable(DFSCyclicPropertyAlgorithm<Roads>())
        requireSendable(FirstVisitOrbit<Int>())
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
        @Test func planarityStrategiesCrossTasks() {
            requireSendable(LeftRightPlanarEmbedding<Roads>())
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        // Swift checks that a stored static property can be read from every task.
        private static let components = Tarjan<Roads>()

        @Test func aStaticStrategyServesEveryTask() async {
            let counts = await inSeveralTasks { Self.roads.stronglyConnectedComponents(using: Self.components).componentCount }
            #expect(counts == Array(repeating: 4, count: 8))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        // A strategy with a cost holds a closure, so each task asks for its own copy.
        private static var fastest: DijkstraSearch<Roads, Nonnegative<Int>> { .dijkstra(weight: .nonnegative(.value)) }

        @Test func aComputedStrategyServesEveryTask() async {
            let routes = await inSeveralTasks { Self.roads.shortestPath(from: "A", to: "D", using: Self.fastest)?.vertices }
            #expect(routes == Array(repeating: ["A", "B", "C", "D"], count: 8))
        }

        @Test func tasksShareOneContractionHierarchy() async {
            let index = Self.roads.contractionHierarchy(weight: .nonnegative(.value))
            let routes = await inSeveralTasks { index.shortestPath(from: "A", to: "D")?.vertices }
            #expect(routes == Array(repeating: ["A", "B", "C", "D"], count: 8))

            let snapshot = index.snapshot()
            let levels = await inSeveralTasks { snapshot.vertexLevels.count }
            #expect(levels == Array(repeating: 4, count: 8))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
        @Test func tasksShareOneLandmarkIndex() async {
            let index = Self.roads.landmarks(["A"], weight: .nonnegative(.value))
            let routes = await inSeveralTasks {
                Self.roads.shortestPath(
                    from: "A",
                    to: "D",
                    using: .aStar(weight: .nonnegative(.value), heuristic: index.heuristic(to: "D"))
                )?.vertices
            }
            #expect(routes == Array(repeating: ["A", "B", "C", "D"], count: 8))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func analysisStrategiesCrossTasks() async {
            let coloring = GreedyColoringAlgorithm<Roads, Int>()
            let colors = await inSeveralTasks { Self.roads.colorGraph(using: coloring).colorCount }
            #expect(colors == Array(repeating: 3, count: 8))
            requireSendable(BetweennessCentrality<Roads>())
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func matchingStrategiesCrossTasks() {
            requireSendable(EdmondsBlossom<Roads>())
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
        @Test func seededGeneratorsCrossTasks() {
            requireSendable(WattsStrogatz<AdjacencyList>(averageDegree: 2, rewiringProbability: 0.1))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        @Test func cliqueStrategiesCrossTasks() {
            requireSendable(BronKerboschCliqueDetection<Roads>())
        }
    #endif
}
