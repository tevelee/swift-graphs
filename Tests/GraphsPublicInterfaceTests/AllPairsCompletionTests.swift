import Graphs
import Testing

struct AllPairsCompletionTests {
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        enum Method: CaseIterable, Sendable {
            case floydWarshall, johnson
        }

        private static func run<G: IncidenceGraph<Int, SimpleEdge<Int>> & VertexListGraph>(
            _ method: Method,
            in graph: G,
            step: @escaping () -> Void
        ) -> BoundAllPairsPaths<G, Int> {
            let weight = CostDefinition<G, Int>.edge { edge in
                if method == .floydWarshall { step() }
                return edge.source == 0 && edge.destination > 1 ? 9 : 1
            }
            switch method {
                case .floydWarshall:
                    return graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight).observing { _ in step() })
                case .johnson:
                    return graph.shortestPathsForAllPairs(using: .johnson(weight: weight).observing { _ in step() })
            }
        }

        @Test(arguments: Method.allCases)
        func cancellationDiscardsEveryRowAndStopsCallbacks(_ method: Method) async {
            // Going through 1 improves two destinations in the same Floyd–Warshall row.
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (0, 2), (1, 3), (0, 3)])
            var count = 0
            let complete = Self.run(method, in: graph) { count += 1 }
            #expect(complete.distance(from: 0, to: 2) == .finite(2))
            #expect(complete.distance(from: 0, to: 3) == .finite(2))
            #expect(complete.distance(from: 2, to: 0) == .infinite)
            #expect(count > 0)

            for stop in 0 ..< count {
                await Task {
                    var steps = 0
                    _ = try? graph.withTaskCancellation { view in
                        let table = Self.run(method, in: view) {
                            steps += 1
                            if steps == stop + 1 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                        // Inspect the table before the enclosing scope throws CancellationError.
                        #expect(table.distances.isEmpty && table.predecessors.isEmpty, "cancelled at callback \(stop + 1)")
                        #expect(table.distance(from: 2, to: 0) == nil)
                    }
                    #expect(Task.isCancelled && steps == stop + 1, "cancelled at callback \(stop + 1)")
                }.value
            }
        }

        @Test(arguments: Method.allCases)
        func ordinaryGraphsStillFinishInACancelledTask(_ method: Method) async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1), (1, 2), (0, 2)])
                withUnsafeCurrentTask { $0?.cancel() }
                let table = Self.run(method, in: graph) {}
                #expect(table.path(from: 0, to: 2)?.vertices == [0, 1, 2])
                #expect(table.distance(from: 2, to: 0) == .infinite)
            }.value
        }
    #endif

    private final class Sources: IncidenceGraph, VertexListGraph {
        let vertexCount = 2
        private var started = false

        func vertices() -> AnyIterator<Int> {
            // Only interrupt the outer enumeration. Each BFS also lists the vertices.
            if started { return AnyIterator((0 ..< vertexCount).makeIterator()) }
            started = true
            var next = 0
            return AnyIterator {
                guard next < self.vertexCount else {
                    withUnsafeCurrentTask { $0?.cancel() }
                    return nil
                }
                defer { next += 1 }
                return next
            }
        }
        func outgoingEdges(of vertex: Int) -> [SimpleEdge<Int>] { [] }
        func outDegree(of vertex: Int) -> Int { 0 }
        func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }
        func destination(of edge: SimpleEdge<Int>) -> Int? { edge.destination }
    }

    @Test func repeatedSearchChecksCancellationWhenTheSourceSequenceEnds() async {
        await Task {
            var examined: [Int] = []
            _ = try? Sources().withTaskCancellation { view in
                let bfs = BreadthFirstSearch<CancellableGraphView<Sources>>()
                let result = view.shortestPathsForAllPairs(using: bfs.allPairs().observing(.vertexExamined) { examined.append($0) })
                #expect(result.distances.isEmpty && result.predecessors.isEmpty)
            }
            #expect(Task.isCancelled && examined == [0, 1])
        }.value
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension AllPairsCompletionTests {
        private final class Fork: IncidenceGraph, VertexListGraph {
            var reads: [Int] = []
            func vertices() -> [Int] { [0, 1, 2] }
            func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [1, 2] : [] }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? {
                reads.append(edge)
                return edge
            }
        }

        @Test(arguments: Method.allCases)
        func cancellationStopsBeforeTheNextBufferedEndpoint(_ method: Method) async {
            await Task {
                let input = Fork()
                _ = try? input.withTaskCancellation { view in
                    let graph = view.orderingOutgoingEdges { $0 < $1 }
                    let table: BoundAllPairsPaths<OrderedIncidences<CancellableGraphView<Fork>>, Int>
                    switch method {
                        case .johnson:
                            table = graph.shortestPathsForAllPairs(
                                using: .johnson(
                                    weight: .edge { _ in
                                        withUnsafeCurrentTask { $0?.cancel() }
                                        return 1
                                    }
                                )
                            )
                        case .floydWarshall:
                            table = graph.shortestPathsForAllPairs(
                                using: .floydWarshall(weight: .uniform(1)).observing { event in
                                    if case .distanceUpdated = event { withUnsafeCurrentTask { $0?.cancel() } }
                                }
                            )
                    }
                    #expect(table.distances.isEmpty)
                }
                #expect(Task.isCancelled)
                #expect(input.reads == [1])
            }.value
        }
    }
#endif
