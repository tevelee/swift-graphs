import Foundation
import Graphs
import Testing

/// Cancels the task that reads it after listing a chosen number of vertices and edges.
///
/// Edges can be repeated, and the graph counts how much is still read after the cancellation.
struct SelfCancellingGraph: VertexListGraph, EdgeListGraph, BidirectionalGraph {
    final class Progress {
        let limit: Int
        var listed = 0

        init(limit: Int) { self.limit = limit }

        func advance() {
            listed += 1
            if listed == limit { withUnsafeCurrentTask { $0?.cancel() } }
        }
    }

    let count: Int
    let outgoing: [[SimpleEdge<Int>]]
    let incoming: [[SimpleEdge<Int>]]
    let progress: Progress

    init(vertexCount: Int, edges: [(Int, Int)], limit: Int) {
        count = vertexCount
        var outgoing = Array(repeating: [SimpleEdge<Int>](), count: vertexCount)
        var incoming = outgoing
        for (source, destination) in edges {
            outgoing[source].append(SimpleEdge(source: source, destination: destination))
            incoming[destination].append(SimpleEdge(source: source, destination: destination))
        }
        self.outgoing = outgoing
        self.incoming = incoming
        progress = Progress(limit: limit)
    }

    private func counting<Element>(_ elements: some Sequence<Element>) -> some Sequence<Element> {
        elements.lazy.map { element in
            progress.advance()
            return element
        }
    }

    func vertices() -> some Sequence<Int> { counting(0 ..< count) }
    var vertexCount: Int { count }
    func edges() -> some Sequence<SimpleEdge<Int>> { counting(outgoing.joined()) }
    var edgeCount: Int { outgoing.reduce(0) { $0 + $1.count } }
    func outgoingEdges(of vertex: Int) -> some Sequence<SimpleEdge<Int>> { counting(outgoing[vertex]) }
    func incomingEdges(of vertex: Int) -> some Sequence<SimpleEdge<Int>> { counting(incoming[vertex]) }
    func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }
    func destination(of edge: SimpleEdge<Int>) -> Int? { edge.destination }
    func outDegree(of vertex: Int) -> Int { outgoing[vertex].count }
    func inDegree(of vertex: Int) -> Int { incoming[vertex].count }
}

struct CancellationTests {
    @Test func cancellationInterruptsGoalLayerInspection() async {
        let checks = await Task {
            let graph = InlineGraph(edges: (1 ... 100).map { (0, $0) })
            var checks = 0
            _ = try? graph.withTaskCancellation { view in
                view.allShortestPaths(
                    from: 0,
                    until: { vertex in
                        checks += 1
                        if vertex != 0 { withUnsafeCurrentTask { $0?.cancel() } }
                        return vertex != 0
                    },
                    using: .bfs().recordingAllPredecessors()
                )
            }
            return checks
        }.value
        #expect(checks == 2)
    }

    @Test func cancellationStopsSeedingBreadthFirstRoots() async {
        let counts = await Task {
            let graph = InlineGraph(vertices: 0 ..< 100) { _ in [Int]() }
            var discoveries = 0
            var examined = 0
            let result = try? graph.withTaskCancellation { view in
                view.shortestDistances(
                    fromAnyOf: 0 ..< 100,
                    using: .bfs().observing { event in
                        switch event {
                            case .vertexDiscovered:
                                discoveries += 1
                                withUnsafeCurrentTask { $0?.cancel() }
                            case .vertexExamined: examined += 1
                            default: break
                        }
                    }
                )
            }
            return (result == nil, discoveries, examined)
        }.value
        #expect(counts.0)
        #expect(counts.1 == 1)
        #expect(counts.2 == 0)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test(arguments: [true, false])
        func cancellationStopsSettlingBoundedRoots(binary: Bool) async {
            let count = await Task {
                let graph = InlineGraph(vertices: 0 ..< 100) { _ in [Int]() }
                var examined = 0
                _ = try? graph.withTaskCancellation { view in
                    let strategy: Dial<CancellableGraphView<InlineGraph<Int, SimpleEdge<Int>>>> =
                        binary ? .zeroOneBFS(weight: .uniform(1)) : .dial(maximumEdgeWeight: 1, weight: .uniform(1))
                    return view.shortestDistances(
                        fromAnyOf: 0 ..< 100,
                        using: strategy.observing(.vertexExamined) { _ in
                            examined += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    )
                }
                return examined
            }.value
            #expect(count == 1)
        }

        @Test func cancellationStopsSettlingWeightedRoots() async {
            let count = await Task {
                let graph = InlineGraph(vertices: 0 ..< 100) { _ in [Int]() }
                var examined = 0
                _ = try? graph.withTaskCancellation { view in
                    view.shortestDistances(
                        fromAnyOf: 0 ..< 100,
                        using: .dijkstra(weight: .uniform(UInt(1))).observing(.vertexExamined) { _ in
                            examined += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    )
                }
                return examined
            }.value
            #expect(count == 1)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func cancellationStopsEnqueuingSiblingsInReverseCuthillMcKee() async {
            let count = await Task {
                let graph = WeightedGraph<Int, Int> { for leaf in 1 ... 100 { (0, leaf, 1) } }
                var enqueued = 0
                _ = try? graph.withTaskCancellation { view in
                    view.vertexOrder(
                        using: .reverseCuthillMcKee().observing { event in
                            if case .vertexEnqueued = event {
                                enqueued += 1
                                if enqueued == 3 { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                        }
                    )
                }
                return enqueued
            }.value
            #expect(count == 3)
        }
    #endif

    private static let ring = (0 ..< 1_000).map { ($0, ($0 + 1) % 1_000) }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func cancellationDuringTheFinalCostLookupDiscardsTiedPaths() async throws {
            final class Stop: Hashable {
                var pathFound = false

                static func == (lhs: Stop, rhs: Stop) -> Bool { lhs === rhs }

                func hash(into hasher: inout Hasher) {
                    if pathFound { withUnsafeCurrentTask { $0?.cancel() } }
                    hasher.combine(ObjectIdentifier(self))
                }
            }

            try await Task {
                // A zero-edge path leaves no other vertices to remove while backtracking.
                let stop = Stop()
                let base = InlineGraph<Stop, SimpleEdge<Stop>>(vertices: [stop], edges: [])
                let graph = try base.withTaskCancellation { $0 }
                let paths = graph.allShortestPaths(
                    from: stop,
                    to: stop,
                    using: .backtrackingDijkstra(weight: .unit).observing { event in
                        if case .pathFound = event { stop.pathFound = true }
                    }
                )
                #expect(stop.pathFound)
                #expect(Task.isCancelled)
                #expect(paths.isEmpty)
                #expect(base.allShortestPaths(from: stop, to: stop, using: .backtrackingDijkstra(weight: .unit)).count == 1)
            }.value
        }

        @Test func cancellationInterruptsPathEnumeration() async {
            let (cancelled, count, plainCount) = await Task {
                let edges = (0 ..< 12).flatMap { [($0, $0 + 1), ($0, $0 + 1)] }
                let base = SelfCancellingGraph(vertexCount: 13, edges: edges, limit: .max)
                var count = 0
                let result = try? base.withTaskCancellation { graph in
                    graph.filterEdges { _ in true }.allShortestPaths(
                        from: 0,
                        to: 12,
                        using: .backtrackingDijkstra(weight: .uniform(UInt(1))).observing { event in
                            if case .pathFound = event {
                                count += 1
                                withUnsafeCurrentTask { $0?.cancel() }
                            }
                        }
                    )
                }
                let complete = base.allShortestPaths(from: 0, to: 12, using: .backtrackingDijkstra(weight: .uniform(UInt(1))))
                return (result == nil, count, complete.count)
            }.value
            #expect(cancelled)
            #expect(count == 1)
            #expect(plainCount == 4_096)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func cancellationInterruptsLongestPathAfterCopyingTheEdges() async {
            let count = await Task {
                var count = 0
                let base = SelfCancellingGraph(vertexCount: 2, edges: Array(repeating: (0, 1), count: 100), limit: .max)
                _ = try? base.withTaskCancellation { graph in
                    graph.longestPath(
                        from: 0,
                        to: 1,
                        weight: .init { _, _ in
                            count += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                            return 1
                        }
                    )
                }
                return count
            }.value
            #expect(count == 1)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test(arguments: [true, false])
        func centralityStopsBetweenIsolatedSources(closeness: Bool) async {
            let count = await Task {
                let graph = SelfCancellingGraph(vertexCount: 100, edges: [], limit: .max)
                var examined = 0
                try? graph.withTaskCancellation { view in
                    func examine(_: Int) {
                        examined += 1
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                    if closeness {
                        _ = view.centrality(using: .closeness().observing(.vertexExamined, examine))
                    } else {
                        _ = view.centrality(using: .degree().observing(.vertexExamined, examine))
                    }
                }
                return examined
            }.value
            #expect(count == 1)
        }
    #endif

    @Test func resultsPassThroughWhenNothingIsCancelled() async throws {
        let reached = try await Task {
            try SelfCancellingGraph(vertexCount: 1_000, edges: Self.ring, limit: .max).withTaskCancellation { graph in
                graph.vertices().reduce(0) { total, vertex in total + graph.outgoingEdges(of: vertex).reduce(0) { count, _ in count + 1 } }
            }
        }.value
        #expect(reached == 1_000)
    }

    @Test func cancellingThrowsAndStopsReading() async throws {
        let (error, listed) = await Task {
            let graph = SelfCancellingGraph(vertexCount: 1_000, edges: Self.ring, limit: 10)
            do {
                _ = try graph.withTaskCancellation { Array($0.vertices()) }
                return (nil as (any Error)?, graph.progress.listed)
            } catch {
                return (error, graph.progress.listed)
            }
        }.value
        #expect(error is CancellationError)
        #expect(listed == 10)
    }

    @Test func aTaskCancelledBeforehandReadsNothing() async throws {
        let (error, didRun) = await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            var didRun = false
            do {
                try SelfCancellingGraph(vertexCount: 2, edges: [(0, 1)], limit: .max).withTaskCancellation { _ in didRun = true }
                return (nil as (any Error)?, didRun)
            } catch {
                return (error, didRun)
            }
        }.value
        #expect(error is CancellationError)
        #expect(!didRun)
    }

    private struct Missing: Error {}

    /// Code in the closure can fail because the graph seemed to end, so the cancellation is what counts.
    @Test(arguments: [(2, true), (.max, false)])
    func cancellationReplacesErrorsFromPartialResults(limit: Int, isCancelled: Bool) async {
        let error = await Task { () -> (any Error)? in
            do {
                try SelfCancellingGraph(vertexCount: 5, edges: [], limit: limit).withTaskCancellation { graph in
                    guard graph.vertices().contains(9) else { throw Missing() }
                }
                return nil
            } catch {
                return error
            }
        }.value
        #expect(error is CancellationError == isCancelled)
        #expect(error is Missing == !isCancelled)
    }

    @Test func propertiesAndCostsAreForwarded() throws {
        var cities = KeyedGraph<String, Int, Int>(vertices: [1, 2]) { ["", "a", "b"][$0] }
        cities.addEdge(from: "a", to: "b", value: 7)
        let cost = try cities.withTaskCancellation { view in
            let cost = view.costFromBase(.value { $0 })
            return view.outgoingEdges(of: "a").reduce(0) { $0 + cost.costToExplore($1, view) }
        }
        #expect(cost == 7)

        var labels = AdjacencyList()
        labels.addVertex { $0[Name.self] = "a" }
        let names = try labels.withTaskCancellation { view in view.vertices().map { view[$0][Name.self] } }
        #expect(names == ["a"])
    }

    private enum Name: VertexProperty { static let defaultValue = "" }

    #if !GRAPHS_USES_TRAITS || (GRAPHS_CONNECTIVITY && GRAPHS_PATHFINDING && GRAPHS_OPTIMIZATION && GRAPHS_ANALYSIS && GRAPHS_PLANARITY)
        private static let edges = [(0, 1), (0, 2), (1, 2), (2, 0), (2, 3), (3, 4), (4, 5), (5, 3), (1, 4), (4, 4)]
        private static let acyclicEdges = [(0, 1), (0, 2), (1, 2), (2, 3), (3, 4), (3, 5), (4, 5), (1, 4)]
        private static let simpleEdges = [(0, 1), (1, 2), (2, 0), (2, 3), (3, 4), (4, 5), (5, 3)]

        /// Cancelling after any number of listed elements must end in `CancellationError`, never in a trap or a partial result.
        @Test(.timeLimit(.minutes(2)), arguments: [edges, acyclicEdges, simpleEdges], [false, true])
        func everyAlgorithmCanBeCancelledAtEveryPoint(edges: [(Int, Int)], isUndirected: Bool) async {
            let count = isUndirected ? undirectedAlgorithms.count : directedAlgorithms.count
            for index in 0 ..< count {
                var limit = 1
                var hasFinished = false
                while !hasFinished {
                    let (cancelled, error, name) = await Task { [limit] in
                        let graph = SelfCancellingGraph(vertexCount: 6, edges: edges, limit: limit)
                        var name = ""
                        do {
                            if isUndirected {
                                let algorithm = undirectedAlgorithms[index]
                                name = algorithm.name
                                try graph.undirected().withTaskCancellation(algorithm.run)
                            } else {
                                let algorithm = directedAlgorithms[index]
                                name = algorithm.name
                                try graph.withTaskCancellation(algorithm.run)
                            }
                            return (Task.isCancelled, nil as (any Error)?, name)
                        } catch {
                            return (Task.isCancelled, error, name)
                        }
                    }.value
                    let isExpected = cancelled ? error is CancellationError : error == nil
                    #expect(isExpected, "\(name) after \(limit)")
                    hasFinished = !cancelled
                    limit += 1
                }
            }
        }

        @Test func matchingCanBeCancelledAtEveryPoint() async {
            typealias Pairs = CancellableGraphView<BipartiteGraphView<SelfCancellingGraph>>
            let edges = [(0, 3), (0, 4), (1, 3), (4, 1), (2, 5), (5, 1), (2, 3)]
            for usesCost in [false, true] {
                var limit = 1
                var isCancelled = true
                while isCancelled {
                    let size: Int?
                    (size, isCancelled) = await Task { [limit] in
                        let graph = SelfCancellingGraph(vertexCount: 6, edges: edges, limit: limit)
                        // Dividing the graph reads it too, and an early end there gives no partitions to match.
                        let matching = BipartiteGraphView(graph).flatMap { view in
                            try? view.withTaskCancellation { (view: Pairs) in
                                usesCost
                                    ? view.maximumMatching(using: .hungarian(minimizing: .uniform(1)))
                                    : view.maximumMatching(using: .hopcroftKarp())
                            }
                        }
                        return (matching?.matchingSize, Task.isCancelled)
                    }.value
                    #expect(size == (isCancelled ? nil : 3), "after \(limit)")
                    limit += 1
                }
            }
        }

        /// Some algorithms read the whole graph first and then work on their copy for a long time.
        @Test(arguments: longRunningAlgorithms.indices)
        func algorithmsThatCopyTheGraphStopBetweenRounds(index: Int) async {
            // Runs the algorithm and cancels it at the given step. Returns the number of steps it took in total.
            func steps(cancellingAt limit: Int) async -> Int {
                await Task {
                    let edges = (0 ..< 60).flatMap { vertex in [1, 7, 11].map { (vertex, (vertex + $0) % 60) } }
                    let graph = SelfCancellingGraph(vertexCount: 60, edges: edges, limit: .max)
                    var steps = 0
                    try? graph.withTaskCancellation { view in
                        longRunningAlgorithms[index].run(view) {
                            steps += 1
                            if steps == limit { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    }
                    return steps
                }.value
            }
            let total = await steps(cancellingAt: .max)
            let cancelled = await steps(cancellingAt: total / 4)
            #expect(total > 40)
            #expect(cancelled < total / 2, "\(longRunningAlgorithms[index].name) took \(cancelled) of \(total) steps")
        }

        /// Johnson's algorithm makes negative weights nonnegative with values it computes from every edge. Those values are wrong
        /// if it is cancelled first, and using them then would stop the program.
        @Test(arguments: 1 ..< 60) func adjustedWeightsAreNotUsedAfterACancellation(limit: Int) async {
            func run<Graph: VertexListGraph & IncidenceGraph>(on graph: Graph) where Graph.VertexDescriptor == Int {
                let weight = CostDefinition<Graph, Int> { edge, graph in (graph.destination(of: edge) ?? 0) % 3 - 2 }
                _ = graph.shortestPathsForAllPairs(using: .johnson(weight: weight))
            }
            let edges = (0 ..< 8).flatMap { source in ((source + 1) ..< 9).filter { $0 < 8 }.map { (source, $0) } }
            await Task {
                try? SelfCancellingGraph(vertexCount: 8, edges: edges.reversed(), limit: limit).withTaskCancellation { run(on: $0) }
            }.value
            await Task {
                try? SelfCancellingGraph(vertexCount: 8, edges: edges.reversed(), limit: limit)
                    .withTaskCancellation { run(on: $0.filterEdges { $0.source != 3 }) }
            }.value
        }

        /// A cancelled query must not taint the same strategy on a later graph.
        @Test func aCancelledPreparationIsNotReused() async throws {
            // The tasks below run one after another, so sharing the algorithm between them is safe.
            struct Shared: @unchecked Sendable {
                let algorithm = ContractionHierarchyShortestPath<CancellableGraph, Nonnegative<Double>>(weight: .nonnegative(.uniform(1)))
            }
            let shared = Shared()
            let edges = (0 ..< 20).map { ($0, ($0 + 1) % 20) }
            for limit in 1 ..< 40 {
                let found = await Task {
                    try? SelfCancellingGraph(vertexCount: 20, edges: edges, limit: limit)
                        .withTaskCancellation { $0.shortestPath(from: 0, to: 19, using: shared.algorithm) != nil }
                }.value
                #expect(found == nil)
            }
            let path = try SelfCancellingGraph(vertexCount: 20, edges: edges, limit: .max)
                .withTaskCancellation { $0.shortestPath(from: 0, to: 19, using: shared.algorithm) }
            #expect(path?.edges.count == 19)
        }
    #endif
}

#if !GRAPHS_USES_TRAITS || (GRAPHS_CONNECTIVITY && GRAPHS_PATHFINDING && GRAPHS_OPTIMIZATION && GRAPHS_ANALYSIS && GRAPHS_PLANARITY)
    struct NamedAlgorithm<Graph> {
        var name: String
        var run: (Graph) -> Void
    }

    private var directedAlgorithms: [NamedAlgorithm<CancellableGraphView<SelfCancellingGraph>>] { algorithms() }
    private var undirectedAlgorithms: [NamedAlgorithm<CancellableGraphView<UndirectedGraphView<SelfCancellingGraph>>>] { algorithms() }

    typealias CancellableGraph = CancellableGraphView<SelfCancellingGraph>

    /// Algorithms that work on a copy of the graph, which report each step they take.
    private var longRunningAlgorithms: [(name: String, run: (CancellableGraph, @escaping () -> Void) -> Void)] {
        let one = CostDefinition<CancellableGraph, Double>.uniform(1)
        var algorithms: [(name: String, run: (CancellableGraph, @escaping () -> Void) -> Void)] = [
            ("floydWarshall", { graph, step in _ = graph.shortestPathsForAllPairs(using: .floydWarshall(weight: one).observing { _ in step() }) }),
            ("johnson", { graph, step in _ = graph.shortestPathsForAllPairs(using: .johnson(weight: one).observing { _ in step() }) }),
            ("blossom", { graph, step in _ = graph.maximumMatching(using: .blossom().observing { _ in step() }) }),
            ("stoerWagner", { graph, step in _ = graph.minimumCut(using: .stoerWagner(weight: one).observing { _ in step() }) }),
            ("dsatur", { graph, step in _ = graph.coloring(using: .dsatur().observing { _ in step() }) }),
            ("smallestLastVertex", { graph, step in _ = graph.vertexOrder(using: .smallestLastVertex().observing { _ in step() }) }),
            ("betweenness", { graph, step in _ = graph.centrality(using: .betweenness().observing { _ in step() }) }),
            ("closeness", { graph, step in _ = graph.centrality(using: .closeness().observing { _ in step() }) }),
            ("pageRank", { graph, step in _ = graph.centrality(using: .pageRank(tolerance: 0).observing { _ in step() }) }),
            ("eigenvector", { graph, step in _ = graph.centrality(using: .eigenvector(tolerance: 0).observing { _ in step() }) }),
            ("edmondsKarp", { graph, step in _ = graph.maximumFlow(from: 0, to: 30, using: .edmondsKarp(capacity: one).observing { _ in step() }) }),
            ("boruvka", { graph, step in _ = graph.minimumSpanningTree(using: .boruvka(weight: one).observing { _ in step() }) }),
            (
                "kShortestPaths",
                { graph, step in _ = graph.kShortestPaths(from: 0, to: 30, k: 20, using: .yen(weight: .nonnegative(one)).observing { _ in step() }) }
            ),
        ]
        algorithms.append(
            (
                "contractionHierarchy",
                { graph, step in
                    let counted = CostDefinition<CancellableGraph, Double>.edge { _ in
                        step()
                        return 1
                    }
                    _ = graph.shortestPath(from: 0, to: 30, using: ContractionHierarchyShortestPath(weight: .nonnegative(counted)))
                }
            )
        )
        #if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
            algorithms.append(("bronKerbosch", { graph, step in _ = graph.cliques(using: .bronKerbosch().observing { _ in step() }) }))
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
            algorithms.append(("vf2", { graph, step in _ = graph.findIsomorphism(to: graph, using: .vf2().observing { _ in step() }) }))
        #endif
        return algorithms
    }

    /// Every algorithm that accepts a general graph of six vertices.
    func algorithms<Graph: VertexListGraph & EdgeListGraph & BidirectionalGraph>() -> [NamedAlgorithm<Graph>]
    where Graph.VertexDescriptor == Int, Graph.EdgeDescriptor: Hashable {
        let one = CostDefinition<Graph, Int>.uniform(1)
        let real = CostDefinition<Graph, Double>.uniform(1)
        #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
            let routing: [NamedAlgorithm<Graph>] = [
                .init(name: "ARA*") { _ = Array($0.pathSolutions(from: 0, to: 5, using: .araStar(weight: .unit, heuristic: .uniform(0)))) },
                .init(name: "LPA*") { _ = $0.planner(from: 0, to: 5, using: .lpaStar(weight: .unit)).path() },
                .init(name: "selected landmarks") { _ = $0.landmarks(count: 2, weight: .unit) },
                .init(name: "timetable") { _ = $0.earliestArrival(from: 0, to: 5, using: .timeDependentDijkstra(departingAt: 0) { _, time in time + 1 }) },
                .init(name: "CBS") { _ = $0.agentSchedules(for: [(0, 5)], using: .conflictBasedSearch(maximumSteps: 5)) },
                .init(name: "D* Lite") { _ = $0.planner(from: 0, to: 5, using: .dStarLite(weight: .unit)).path() },
                .init(name: "ALT") { _ = $0.landmarks([0, 5], weight: .unit) },
                .init(name: "anytime A*") { _ = Array($0.pathSolutions(from: 0, to: 5, using: .anytimeAStar(weight: .unit, heuristic: .uniform(0)))) },
                .init(name: "Pareto") { _ = Array($0.paretoPaths(from: 0, to: 5, using: .multiObjectiveDijkstra(minimizing: .unit, .unit))) },
            ]
        #else
            let routing: [NamedAlgorithm<Graph>] = []
        #endif
        var common: [NamedAlgorithm<Graph>] = [
            .init(name: "bfs") { _ = $0.traverse(from: 0, using: .bfs()) },
            .init(name: "dfs") { _ = $0.traverse(from: 0, using: .dfs()) },
            .init(name: "search") { _ = Array($0.search(from: 0, using: .bfs())) },
            .init(name: "dijkstra") { _ = $0.shortestPath(from: 0, to: 5, using: .dijkstra(weight: .nonnegative(one))) },
            .init(name: "IDA*") { _ = $0.shortestPath(from: 0, to: 5, using: .idaStar(weight: .unit, heuristic: .uniform(0))) },
            .init(name: "bidirectionalBFS") { _ = $0.shortestPath(from: 0, to: 5, using: .bidirectionalBFS()) },
            .init(name: "widest") { _ = $0.shortestPath(from: 0, to: 5, using: .widest(weight: one)) },
            .init(name: "minimax") { _ = $0.shortestPath(from: 0, to: 5, using: .minimax(weight: one)) },
            .init(name: "flowField") { _ = $0.flowField(toward: [4, 5], using: .bfs()).nextStep(from: 0) },
            .init(name: "predecessorSubgraph") {
                _ = $0.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors()).predecessorSubgraph(to: 5, in: $0)
            },
            .init(name: "bidirectionalDijkstra") { _ = $0.shortestPath(from: 0, to: 5, using: .bidirectionalDijkstra(weight: .nonnegative(real))) },
            .init(name: "aStar") { _ = $0.shortestPath(from: 0, to: 5, using: .aStar(weight: .nonnegative(one), heuristic: .uniform(0))) },
            .init(name: "contractionHierarchy") {
                _ = $0.shortestPath(from: 0, to: 5, using: ContractionHierarchyShortestPath(weight: .nonnegative(real), vertexRank: { $0 }))
            },
            .init(name: "shortestPaths bellmanFord") { _ = $0.shortestPaths(from: 0, using: .bellmanFord(weight: one)) },
            .init(name: "shortestPaths spfa") { _ = $0.shortestPaths(from: 0, using: .spfa(weight: one)) },
            .init(name: "shortestRoute heldKarp") { _ = $0.shortestRoute(from: 0, visiting: [3, 5, 1], using: .heldKarp(weight: .nonnegative(one))) },
            .init(name: "shortestRoute twoOpt") { _ = $0.shortestRoute(from: 0, visiting: [3, 5, 1], using: .twoOpt(weight: .nonnegative(one))) },
            .init(name: "blossom") { _ = $0.maximumMatching(using: .blossom()) },
            .init(name: "shortestPath bfs") { _ = $0.shortestPath(from: 0, to: 5) },
            .init(name: "shortestDistances bfs") { _ = $0.shortestDistances(from: 0, using: .bfs()) },
            .init(name: "shortestDistances dial") { _ = $0.shortestDistances(from: 0, using: .dial(maximumEdgeWeight: 1, weight: one)) },
            .init(name: "allPaths") { _ = $0.allPaths(from: 0, to: 5) },
            .init(name: "allShortestPaths") { _ = $0.allShortestPaths(from: 0, to: 5, using: .backtrackingDijkstra(weight: .nonnegative(real))) },
            .init(name: "kShortestPaths") { _ = $0.kShortestPaths(from: 0, to: 5, k: 4, using: .yen(weight: .nonnegative(real))) },
            .init(name: "floydWarshall") { _ = $0.shortestPathsForAllPairs(using: .floydWarshall(weight: one)) },
            .init(name: "johnson") { _ = $0.shortestPathsForAllPairs(using: .johnson(weight: real)) },
            .init(name: "topologicalSort kahn") { _ = $0.topologicalSort(using: .kahn()) },
            .init(name: "topologicalSort dfs") { _ = $0.topologicalSort(using: .dfs()) },
            .init(name: "topologicalGenerations") { _ = $0.topologicalGenerations() },
            .init(name: "transitiveReduction") { _ = $0.transitiveReduction().map { Array($0.edges()) } },
            .init(name: "BFS path count") { _ = $0.shortestPathCount(from: 0, to: 5, using: .bfs()) },
            .init(name: "BFS predecessors") { _ = $0.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors()).allPaths(to: 5, in: $0) },
            .init(name: "Dial predecessors") { _ = $0.shortestPaths(from: 0, using: .dial(maximumEdgeWeight: 1, weight: one).recordingAllPredecessors()) },
            .init(name: "Dijkstra predecessors") { _ = $0.shortestPaths(from: 0, using: .dijkstra(weight: .nonnegative(one)).recordingAllPredecessors()) },
            .init(name: "eccentricities") { _ = $0.eccentricities(using: .bfs()) },
            .init(name: "shortestPath dag") { _ = $0.shortestPath(from: 0, to: 5, using: .dag(weight: one)) },
            .init(name: "longestPath dag") { _ = $0.longestPath(from: 0, to: 5, using: .dag(weight: one)) },
            .init(name: "tied dijkstra") { _ = $0.allShortestPaths(from: 0, to: 5, using: .dijkstra(weight: .nonnegative(one)).recordingAllPredecessors()) },
            .init(name: "pathCount") { _ = $0.pathCount(from: 0, to: 5) },
            .init(name: "longestPath") { _ = $0.longestPath(from: 0, to: 5, weight: one) },
            .init(name: "critical path") { _ = $0.longestPath(weight: one) },
            .init(name: "findCycle") { _ = $0.findCycle() },
            .init(name: "condensation") { _ = $0.condensation() },
            .init(name: "condensation kosaraju") { _ = $0.condensation(using: .kosaraju()) },
            .init(name: "connectedComponents dfs") { _ = $0.connectedComponents(using: .dfs()) },
            .init(name: "connectedComponents unionFind") { _ = $0.connectedComponents(using: .unionFind()) },
            .init(name: "articulationPoints") { _ = $0.articulationPoints(using: .tarjan()) },
            .init(name: "kruskal") { _ = $0.minimumSpanningTree(using: .kruskal(weight: one)) },
            .init(name: "prim") { _ = $0.minimumSpanningTree(using: .prim(weight: one)) },
            .init(name: "boruvka") { _ = $0.minimumSpanningTree(using: .boruvka(weight: one)) },
            .init(name: "fordFulkerson") { _ = $0.maximumFlow(from: 0, to: 5, using: .fordFulkerson(capacity: one)) },
            .init(name: "edmondsKarp") { _ = $0.maximumFlow(from: 0, to: 5, using: .edmondsKarp(capacity: one)) },
            .init(name: "dinic") { _ = $0.maximumFlow(from: 0, to: 5, using: .dinic(capacity: one)) },
            .init(name: "minimumCostFlow") { _ = $0.minimumCostFlow(from: 0, to: 5, using: .successiveShortestPaths(capacity: one, unitCost: one)) },
            .init(name: "stoerWagner") { _ = $0.minimumCut(using: .stoerWagner(weight: one)) },
            .init(name: "coloring greedy") { _ = $0.coloring(using: .greedy()) },
            .init(name: "coloring dsatur") { _ = $0.coloring(using: .dsatur()) },
            .init(name: "coloring welshPowell") { _ = $0.coloring(using: .welshPowell()) },
            .init(name: "coloring sequential") { _ = $0.coloring(using: .sequential(orderUsing: .smallestLastVertex())) },
            .init(name: "smallestLastVertex") { _ = $0.vertexOrder(using: .smallestLastVertex()) },
            .init(name: "reverseCuthillMcKee") { _ = $0.vertexOrder(using: .reverseCuthillMcKee()) },
            .init(name: "isBipartite") { _ = $0.isBipartite() },
            .init(name: "isConnected") { _ = $0.isConnected() },
            .init(name: "isCyclic") { _ = $0.isCyclic() },
            .init(name: "isTree") { _ = $0.isTree() },
            .init(name: "hasEulerianPath") { _ = $0.hasEulerianPath() },
            .init(name: "hasEulerianCycle") { _ = $0.hasEulerianCycle() },
            .init(name: "isPlanar leftRight") { _ = $0.isPlanar(using: .leftRight()) },
            .init(name: "isPlanar eulerFormula") { _ = $0.isPlanar(using: .eulerFormula()) },
            .init(name: "planarEmbedding") { _ = $0.planarEmbedding(using: .leftRight()) },
            .init(name: "planarDrawing") { _ = $0.planarDrawing(using: .chrobakPayne()) },
            .init(name: "centrality degree") { _ = $0.centrality(using: .degree()) },
            .init(name: "centrality closeness") { _ = $0.centrality(using: .closeness()) },
            .init(name: "centrality betweenness") { _ = $0.centrality(using: .betweenness()) },
            .init(name: "centrality eigenvector") { _ = $0.centrality(using: .eigenvector()) },
            .init(name: "centrality pageRank") { _ = $0.centrality(using: .pageRank()) },
            .init(name: "louvain") { _ = $0.communities(using: .louvain()) },
            .init(name: "snapshot") { _ = $0.snapshot() },
        ]
        #if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
            common.append(contentsOf: [
                .init(name: "eulerianPath") { _ = $0.eulerianPath(using: .hierholzer()) },
                .init(name: "eulerianCycle") { _ = $0.eulerianCycle(using: .hierholzer()) },
                .init(name: "hamiltonianPath") { _ = $0.hamiltonianPath(using: .backtracking()) },
                .init(name: "hamiltonianPath from") { _ = $0.hamiltonianPath(from: 0, using: .backtracking()) },
                .init(name: "hamiltonianCycle") { _ = $0.hamiltonianCycle(using: .backtracking()) },
                .init(name: "hamiltonianPath heuristic") { _ = $0.hamiltonianPath(using: .heuristic()) },
                .init(name: "hamiltonianCycle heuristic") { _ = $0.hamiltonianCycle(using: .heuristic()) },
                .init(name: "satisfiesDirac") { _ = $0.satisfiesDirac() },
                .init(name: "satisfiesOre") { _ = $0.satisfiesOre() },
            ])
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
            common.append(.init(name: "bronKerbosch") { _ = $0.cliques(using: .bronKerbosch()) })
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
            common.append(contentsOf: [
                .init(name: "vf2") { _ = $0.findIsomorphism(to: $0, using: .vf2()) },
                .init(name: "weisfeilerLehman") { _ = $0.isIsomorphic(to: $0, using: .weisfeilerLehman()) },
            ])
        #endif
        common.append(contentsOf: routing)
        return common
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    @Test func cancelledLandmarkBuildStopsReadingDuplicateInputs() async {
        await Task {
            let graph = WeightedGraph<Int, UInt> { (0, 1, 1) }
            var count = 0
            let inputs = (0 ..< 1_000).lazy.map { _ in
                count += 1
                if count == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return 0
            }
            #expect(throws: CancellationError.self) {
                try graph.withTaskCancellation { view in
                    _ = view.landmarks(inputs, weight: view.costFromBase(.value))
                }
            }
            #expect(count == 2)
        }.value
    }

    @Test func cancelledAgentSearchStopsReportingPlans() async {
        await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            var agents: [Int] = []
            #expect(throws: CancellationError.self) {
                try graph.withTaskCancellation { view in
                    _ = view.agentSchedules(
                        for: [(0, 0), (1, 1)],
                        using: .conflictBasedSearch(maximumSteps: 1).observing { event in
                            switch event {
                                case .planning(let agent): agents.append(agent)
                            }
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    )
                }
            }
            #expect(agents == [0])
        }.value
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func cancelledBidirectionalLayerStopsPublishingVisits() async {
        await Task {
            let graph = WeightedGraph<Int, UInt> {
                for vertex in 1 ... 5 {
                    (0, vertex, 1)
                    (vertex + 5, 11, 1)
                }
            }
            var visits: [Int] = []
            #expect(throws: CancellationError.self) {
                try graph.withTaskCancellation { view in
                    _ = view.shortestPath(
                        from: 0,
                        to: 11,
                        using: .bidirectionalBFS().observing(.vertexExamined) { vertex in
                            visits.append(vertex)
                            if visits.count == 3 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    )
                }
            }
            #expect(visits.count == 3)
        }.value
    }
#endif
