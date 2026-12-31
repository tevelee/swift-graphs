import Foundation
import Graphs
import Testing

/// Searches must not call themselves once per vertex of a path. A task runs on a thread with a small stack,
/// which a graph of a few hundred vertices could overflow. An overflow ends the whole test process.
struct DeepGraphTests {
    private static let vertexCount = 2_000

    /// Runs `body` on a thread with as much stack as a task gets on Apple platforms.
    private func onSmallStack<Value: Sendable>(_ body: @escaping @Sendable () -> Value) async -> Value {
        await withCheckedContinuation { continuation in
            let thread = Thread { continuation.resume(returning: body()) }
            thread.stackSize = 512 * 1_024
            thread.start()
        }
    }

    /// A path that a search from its first vertex follows to the end.
    /// `stride` edges join each vertex to the next ones, so 2 gives a triangulated strip.
    private static func path(stride: Int = 1) -> (graph: AdjacencyList, vertices: [OrderedVertexStorage.Vertex]) {
        var graph = AdjacencyList()
        let vertices = (0 ..< vertexCount).map { _ in graph.addVertex() }
        for step in 1 ... stride {
            for index in vertices.indices.dropLast(step) { graph.addEdge(from: vertices[index], to: vertices[index + step]) }
        }
        return (graph, vertices)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func dagStrategiesFollowLongPaths() async {
            let lengths = await onSmallStack {
                let (graph, vertices) = Self.path()
                let source = vertices[0]
                let goal = vertices[Self.vertexCount - 1]
                let strategy = DAGPaths<AdjacencyList, Int>(weight: .uniform(1))
                return [
                    graph.shortestPath(from: source, to: goal, using: strategy)?.vertices.count,
                    graph.longestPath(from: source, to: goal, using: strategy)?.vertices.count,
                ]
            }
            #expect(lengths == [Self.vertexCount, Self.vertexCount])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        private static func remainingHops(in vertices: [OrderedVertexStorage.Vertex]) -> Heuristic<AdjacencyList, UInt> {
            let remaining = Dictionary(uniqueKeysWithValues: vertices.enumerated().map { ($0.element, UInt(vertices.count - $0.offset - 1)) })
            return Heuristic { vertex, _ in remaining[vertex]! }
        }

        @Test func pathfindingStrategiesFollowLongPaths() async {
            let lengths = await onSmallStack {
                let (graph, vertices) = Self.path()
                let source = vertices[0]
                let goal = vertices[Self.vertexCount - 1]
                let estimate = Self.remainingHops(in: vertices)
                return [
                    graph.shortestPath(from: source, to: goal, using: .idaStar(weight: .unit, heuristic: estimate))?.vertices.count,
                    graph.shortestPath(from: source, to: goal, using: .bidirectionalBFS())?.vertices.count,
                    graph.shortestPath(from: source, to: goal, using: .widest(weight: .unit))?.vertices.count,
                    graph.shortestPath(from: source, to: goal, using: .minimax(weight: .unit))?.vertices.count,
                ]
            }
            #expect(lengths == Array(repeating: Self.vertexCount, count: 4))
        }

        @Test func dijkstraEnumeratesDeepTiedPaths() async {
            let lengths = await onSmallStack {
                var (graph, vertices) = Self.path()
                graph.addEdge(from: vertices[0], to: vertices[1])
                let strategy = Dijkstra<AdjacencyList, UInt>(weight: .unit).recordingAllPredecessors()
                return graph.allShortestPaths(from: vertices[0], to: vertices[Self.vertexCount - 1], using: strategy).map(\.vertices.count)
            }
            #expect(lengths == [Self.vertexCount, Self.vertexCount])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
        @Test func routeStrategiesFollowLongPaths() async {
            let lengths = await onSmallStack {
                let (graph, vertices) = Self.path()
                let source = vertices[0]
                let goal = vertices[Self.vertexCount - 1]
                let estimate = Self.remainingHops(in: vertices)
                let repairing = graph.pathSolutions(from: source, to: goal, using: .araStar(weight: .unit, heuristic: estimate))
                let service = graph.earliestArrival(from: source, to: goal, using: .timeDependentDijkstra(departingAt: 0) { _, time in time + 1 })
                let solutions = graph.pathSolutions(from: source, to: goal, using: .anytimeAStar(weight: .unit, heuristic: .uniform(0)))
                let routes = graph.paretoPaths(from: source, to: goal, using: .multiObjectiveDijkstra(minimizing: .unit, .unit))
                return [
                    graph.planner(from: source, to: goal, using: .lpaStar(weight: .unit)).path()?.vertices.count,
                    repairing.makeIterator().next()?.path.vertices.count,
                    service?.path.vertices.count,
                    graph.planner(from: source, to: goal, using: .dStarLite(weight: .unit)).path()?.vertices.count,
                    solutions.makeIterator().next()?.path.vertices.count,
                    routes.makeIterator().next()?.path.vertices.count,
                ]
            }
            #expect(lengths == Array(repeating: Self.vertexCount, count: 6))
        }
    #endif

    @Test func savedPredecessorsEnumerateDeepTiesOnASmallStack() async {
        let lengths = await onSmallStack {
            var (graph, vertices) = Self.path()
            graph.addEdge(from: vertices[0], to: vertices[1])
            let goal = vertices[Self.vertexCount - 1]
            let saved = graph.shortestPaths(from: vertices[0], using: .bfs().recordingAllPredecessors())
            let paths = saved.allPaths(to: goal, in: graph)
            return paths.map(\.vertices.count) + [graph.shortestPathCount(from: vertices[0], to: goal) ?? 0]
        }
        #expect(lengths == [Self.vertexCount, Self.vertexCount, 2])
    }

    @Test func bipartiteChecksFollowLongPaths() async {
        let answers = await onSmallStack {
            let graph = Self.path().graph
            return [graph.isBipartite(), graph.reversed().isBipartite(), graph.undirected().isBipartite()]
        }
        #expect(answers == [true, true, true])
        #expect(await onSmallStack { Self.path(stride: 2).graph.isBipartite() } == false)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
        @Test func planarityChecksFollowLongPaths() async {
            #expect(await onSmallStack { Self.path(stride: 2).graph.isPlanar() })
        }

        @Test func planarEmbeddingsFollowLongPaths() async {
            let isEmbedded = await onSmallStack {
                if case .planar = Self.path(stride: 2).graph.planarEmbedding() { true } else { false }
            }
            #expect(isEmbedded)
        }

        @Test func planarDrawingsFollowLongPaths() async {
            #expect(await onSmallStack { Self.path(stride: 2).graph.planarDrawing() != nil })
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
        @Test func hamiltonianSearchesFollowLongPaths() async {
            let lengths = await onSmallStack {
                let (graph, vertices) = Self.path()
                return [
                    graph.hamiltonian.path(from: vertices[0], using: .backtracking()),
                    graph.hamiltonian.path(from: vertices[0], using: .heuristic()),
                    graph.hamiltonian.path(from: vertices[0], to: vertices[Self.vertexCount - 1], using: .backtracking()),
                    graph.hamiltonian.path(from: vertices[0], to: vertices[Self.vertexCount - 1], using: .heuristic()),
                ].map { $0?.edges.count }
            }
            #expect(lengths == Array(repeating: Self.vertexCount - 1, count: 4))
        }

        @Test func hamiltonianCyclesFollowLongRings() async {
            let lengths = await onSmallStack {
                var (graph, vertices) = Self.path()
                graph.addEdge(from: vertices[Self.vertexCount - 1], to: vertices[0])
                return [graph.hamiltonian.cycle(using: .backtracking()), graph.hamiltonian.cycle(using: .heuristic())].map { $0?.edges.count }
            }
            #expect(lengths == [Self.vertexCount, Self.vertexCount])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
        @Test func isomorphismSearchesMatchLongPaths() async {
            let answers = await onSmallStack {
                let (graph, _) = Self.path()
                // The same path with its vertices listed from the other end, so the first guess does not match.
                var relabeled = AdjacencyList()
                let vertices = (0 ..< Self.vertexCount).map { _ in relabeled.addVertex() }
                for index in vertices.indices.dropFirst() { relabeled.addEdge(from: vertices[index], to: vertices[index - 1]) }
                return [graph.isIsomorphic(to: relabeled, using: .vf2()), graph.isIsomorphic(to: relabeled, using: .weisfeilerLehman())]
            }
            #expect(answers == [true, true])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func dinicSendsFlowAlongLongPaths() async {
            let flow = await onSmallStack {
                let (graph, vertices) = Self.path()
                return graph.flow(from: vertices[0], to: vertices[Self.vertexCount - 1]).maximum(using: .dinic(capacity: .uniform(3.0))).flowValue
            }
            #expect(flow == 3)
        }
    #endif
}
