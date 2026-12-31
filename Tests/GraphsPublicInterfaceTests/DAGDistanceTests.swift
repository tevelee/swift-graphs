import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    struct DAGDistanceTests {
        private final class SinglePass: TopologicallyOrderedGraph {
            let topologicalOrder = [0, 1, 2, 3, 5, 4]
            let arcs = [
                (0, 2, 1), (0, 2, 4), (0, 1, 2), (0, 2, 4), (0, 3, 2),
                (0, 4, 99), (1, 3, 1), (2, 3, -1), (5, 4, 1),
            ]
            var opened: [Int] = []
            var vertexCount: Int { topologicalOrder.count }
            func vertices() -> [Int] { [3, 2, 4, 0, 1, 5] }
            func source(of edge: Int) -> Int? { arcs[edge].0 }
            func destination(of edge: Int) -> Int? { arcs[edge].1 }
            func outDegree(of vertex: Int) -> Int { arcs.count { $0.0 == vertex } }
            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { opened.append(vertex) }
                return opened.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
            }
        }

        @Test func criticalPathsRemainCountableAfterOneRead() throws {
            let graph = SinglePass()
            var costs: [Int] = []
            let weight = CostDefinition<SinglePass, Int> { edge, input in
                costs.append(edge)
                return input.arcs[edge].2
            }
            let critical = try #require(graph.longestPathSubgraph(from: 0, to: 3, weight: weight))
            #expect(Array(critical.vertices()) == [3, 2, 0, 1])
            #expect(Array(critical.topologicalOrder) == [0, 1, 2, 3])
            #expect(critical.pathCounts(from: 0) == [0: 1, 1: 1, 2: 2, 3: 3])
            #expect(critical.edge(from: 0, to: 2) == 1)
            #expect(Array(critical.outgoingEdges(of: 0)) == [1, 2, 3])
            let branch = critical.filterVertices { $0 != 1 }
            #expect(branch.pathCounts(from: 0)?[3] == 2)
            #expect(graph.opened == [0, 1, 2, 3, 4])
            #expect(costs == Array(0 ... 7))
        }

        @Test func sortedCriticalPathsKeepSelectionOrder() throws {
            let input = SinglePass()
            var comparisons = 0
            let dag = input.induced(by: [2, 0, 3, 1, 5, 4]).orderingOutgoingEdges {
                comparisons += 1
                return $0 > $1
            }
            let critical = try #require(
                dag.longestPathSubgraph(from: 0, to: 3, weight: .init { edge, _ in input.arcs[edge].2 })
            )
            let work = comparisons
            #expect(Array(critical.outgoingEdges(of: 0)) == [3, 2, 1])
            #expect(critical.edge(from: 0, to: 2) == 3)
            #expect(Array(critical.edges()) == [7, 1, 2, 3, 6])
            #expect(critical.edgeCount == 5)
            let branch = critical.filterVertices { $0 != 1 }
            #expect(Array(branch.edges()) == [7, 1, 3])
            #expect(branch.pathCounts(from: 0)?[3] == 2)

            // Traversal sorts the two tied parallel edges, but enumeration keeps their original order.
            let prefix = try #require(branch.longestPathSubgraph(from: 0, to: 2, weight: .uniform(1)))
            #expect(Array(prefix.edges()) == [1, 3])
            #expect(Array(prefix.outgoingEdges(of: 0)) == [3, 1])
            #expect(prefix.pathCounts(from: 0)?[2] == 2)
            let reduced = try #require(critical.transitiveReduction())
            #expect(Array(reduced.edges()) == [7, 2, 3, 6])
            #expect(Array(reduced.outgoingEdges(of: 0)) == [3, 2])
            #expect(comparisons == work)
            #expect(input.opened == [0, 1, 2, 3, 4])
        }

        @Test func directAndStrategyQueriesShareSignedRows() throws {
            let graph = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3, 4]) {
                (0, 1, -2)
                (0, 1, -3)
                (1, 2, -1)
                (3, 4, 5)
            }
            let dag = try #require(graph.acyclicView())
            let minimum = [0: 0, 1: -3, 2: -4]
            #expect(dag.checkedShortestDistances(from: 0, weight: .value) == minimum)
            #expect(dag.checkedLongestDistances(from: 0, weight: .value) == [0: 0, 1: -2, 2: -3])
            #expect(dag.pathCounts(from: 0) == [0: 1, 1: 2, 2: 2, 3: 0, 4: 0])
            #expect(dag.shortestDistances(from: 0, using: .dag(weight: .value)) == minimum)
            var visited: [Int] = []
            var map = IndexedPropertyMap<Int, Int?>(count: 5, repeating: nil)
            let complete = dag.shortestDistances(
                from: 0,
                storingIn: &map,
                using: .dag(weight: .value).observing(.edgeExamined) { visited.append(graph[$0]) }
            )
            #expect(complete)
            #expect(visited == [-2, -3, -1])
            #expect(map[0] == 0 && map[1] == -3 && map[2] == -4 && map[3] == nil)
            let rows = dag.lazy.shortestDistancesForAllPairs(repeating: .dag(weight: .value))
            #expect(rows.first { $0.source == 0 }?.distances == minimum)
        }

        @Test func absentSourceAndUnreachableTarget() throws {
            let graph = WeightedGraph<Int, Int>(vertices: [1, 2]) {}
            let dag = try #require(graph.acyclicView())
            #expect(dag.pathCounts(from: 0) == nil)
            #expect(dag.checkedShortestDistances(from: 0, weight: .value) == nil)
            #expect(dag.checkedLongestDistances(from: 0, weight: .value) == nil)
            #expect(dag.longestPathSubgraph(from: 1, to: 2, weight: .value) == nil)
            #expect(dag.longestPathSubgraph(from: 1, to: 0, weight: .value) == nil)
            let point = try #require(dag.longestPathSubgraph(from: 1, to: 1, weight: .value))
            #expect(Array(point.vertices()) == [1])
            #expect(point.pathCounts(from: 1) == [1: 1])
            let empty = try #require(WeightedGraph<Int, Int>().acyclicView())
            #expect(empty.pathCounts(from: 1) == nil)
            #expect(empty.propagated(initial: { _ in 1 }, along: { value, _ in value }, combining: +)?.isEmpty == true)
        }

        @Test func retainOnlyEdgesAndVerticesOnAnOptimum() throws {
            let graph = WeightedGraph<Int, Int> {
                (0, 1, 2)
                (0, 1, 2)
                (0, 1, 1)
                (0, 2, 4)
                (1, 3, 3)
                (2, 3, 1)
                (0, 3, 2)
                (3, 4, -1)
                (0, 5, 100)
            }
            let dag = try #require(graph.acyclicView())
            let view = try #require(dag.longestPathSubgraph(from: 0, to: 4, weight: .value))
            #expect(Set(view.vertices()) == [0, 1, 2, 3, 4])
            #expect(view.edges().map { graph[$0] }.sorted() == [-1, 1, 2, 2, 3, 4])
            let entering = try #require(view.pathCounts(from: 0))
            let leaving = try #require(view.reversed().pathCounts(from: 4))
            #expect(entering[4] == 3)
            #expect(leaving[0] == 3)
            let required = view.topologicalOrder.filter { entering[$0]! * leaving[$0]! == entering[4] }
            #expect(Array(required) == [0, 3, 4])
            let backwards = try #require(dag.reversed().longestPathSubgraph(from: 4, to: 0, weight: .value))
            #expect(Set(backwards.edges()) == Set(view.edges()))
        }

        @Test func rejectOverflowWithoutDiscardingRepresentableOptima() throws {
            let graph = WeightedGraph<Int, Int8> {
                (0, 1, 125)
                (1, 2, 10)
                (0, 2, 120)
                (2, 3, -100)
            }
            let dag = try #require(graph.acyclicView())
            #expect(dag.checkedShortestDistances(from: 0, weight: .value)?[3] == 20)
            #expect(dag.checkedLongestDistances(from: 0, weight: .value) == nil)
            let critical = try #require(dag.longestPathSubgraph(from: 0, to: 3, weight: .value))
            #expect(Array(critical.topologicalOrder) == [0, 1, 2, 3])
            let negative = WeightedGraph<Int, Int8> {
                (0, 1, .min)
                (1, 2, -1)
                (0, 2, -126)
            }
            let below = try #require(negative.acyclicView())
            #expect(below.checkedLongestDistances(from: 0, weight: .value)?[2] == -126)
            #expect(below.checkedShortestDistances(from: 0, weight: .value) == nil)
            var map = DictionaryPropertyMap<Int, Int8?>(defaultValue: nil)
            let complete = below.shortestDistances(from: 0, storingIn: &map, using: .dag(weight: .value))
            #expect(!complete && map[0] == nil)
            #expect(dag.checkedShortestDistances(from: 0, weight: .uniform(Double.infinity)) == nil)
            #expect(dag.checkedLongestDistances(from: 0, weight: .uniform(Double.nan)) == nil)
        }

        @Test func chooseAWidthForExponentiallyManyPaths() throws {
            var graph = WeightedGraph<Int, Int>(vertices: Array(0 ... 8)) {}
            for v in 0 ..< 8 {
                graph.addEdge(from: v, to: v + 1, value: 1)
                graph.addEdge(from: v, to: v + 1, value: 1)
            }
            let dag = try #require(graph.acyclicView())
            #expect(dag.pathCounts(from: 0, as: UInt8.self) == nil)
            #expect(dag.pathCounts(from: 0, as: UInt16.self)?[8] == 256)
            #expect(dag.filterVertices { $0 != 8 }.pathCounts(from: 0, as: UInt8.self)?[7] == 128)
        }

        @Test func cancelledObservationStopsBeforeReadingWeights() async {
            let cancelled = await Task {
                let graph = WeightedGraph<Int, Int> {
                    (0, 1, -1)
                    (1, 2, -3)
                }
                guard let dag = graph.acyclicView() else { return false }
                var visits = 0
                var reads = 0
                do {
                    try dag.withTaskCancellation { view in
                        let weight = CostDefinition<CancellableGraphView<DAGView<WeightedGraph<Int, Int>>>, Int> { edge, _ in
                            reads += 1
                            return graph[edge]
                        }
                        let row = view.shortestDistances(
                            from: 0,
                            using: .dag(weight: weight).observing(.edgeExamined) { _ in
                                visits += 1
                                withUnsafeCurrentTask { $0?.cancel() }
                            }
                        )
                        #expect(row.isEmpty)
                        #expect(view.pathCounts(from: 0) == nil)
                    }
                } catch is CancellationError {
                    return visits == 1 && reads == 0
                } catch { return false }
                return false
            }.value
            #expect(cancelled)
        }
    }
#endif
