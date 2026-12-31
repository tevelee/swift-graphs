import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    struct DAGRowReplayTests {
        private final class Input: TopologicallyOrderedGraph {
            let topologicalOrder = [0, 1, 2, 3]
            let vertexCount = 4
            var opened: [Int] = []
            var sources: [Int] = []
            var listings = 0

            func vertices() -> AnyIterator<Int> {
                listings += 1
                var iterator = (listings == 1 ? [1, 0, 3, 2] : []).makeIterator()
                return AnyIterator {
                    guard let vertex = iterator.next() else { return nil }
                    self.sources.append(vertex)
                    return vertex
                }
            }

            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { opened.append(vertex) }
                if opened.contains(vertex) { return [] }
                return [[0], [1, 2], [3], []][vertex]
            }

            func source(of edge: Int) -> Int? { [0, 1, 1, 2][edge] }
            func destination(of edge: Int) -> Int? { [1, 2, 2, 3][edge] }
            func outDegree(of vertex: Int) -> Int { [1, 2, 1, 0][vertex] }
        }

        @Test func cancellationOnTheFirstReplayedEdgeSkipsItsCost() async {
            await Task {
                let graph = Input()
                var examined: [Int] = []
                var priced: [Int] = []
                let completed: Void? = try? graph.withTaskCancellation { view in
                    let strategy = DAGPaths<CancellableGraphView<Input>, Int>(
                        weight: .edge {
                            priced.append($0)
                            return 1
                        }
                    ).observing(.edgeExamined) { edge in
                        examined.append(edge)
                        if examined.count == 5 { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    #expect(view.lazy.shortestDistancesForAllPairs(repeating: strategy).map(\.source) == [1])
                }
                #expect(completed == nil)
                #expect(examined == [1, 2, 3, 0, 1])
                #expect(priced == [1, 2, 3, 0])
                #expect(graph.sources == [1, 0])
                #expect(graph.opened == [1, 2, 3, 0])
            }.value
        }

        @Test func signedRowsFollowSourceOrderAndReadCostsAgain() {
            let graph = Input()
            var weights = [3, 2, -2, 1]
            var examined: [Int] = []
            let strategy = DAGPaths<Input, Int>(weight: .edge { weights[$0] })
                .observing(.edgeExamined) { examined.append($0) }
            var rows = graph.lazy.shortestDistancesForAllPairs(repeating: strategy).makeIterator()
            #expect(graph.listings == 0)
            let first = rows.next()
            #expect(first?.source == 1)
            #expect(first?.distances == [1: 0, 2: -2, 3: -1])
            #expect(graph.sources == [1])
            #expect(graph.opened == [1, 2, 3])
            weights[1] = -4
            let second = rows.next()
            #expect(second?.source == 0)
            #expect(second?.distances == [0: 0, 1: 3, 2: -1, 3: 0])
            #expect(rows.next()?.distances == [3: 0])
            #expect(rows.next()?.distances == [2: 0, 3: 1])
            #expect(rows.next() == nil)
            #expect(graph.listings == 1)
            #expect(graph.opened == [1, 2, 3, 0])
            #expect(examined == [1, 2, 3, 0, 1, 2, 3, 3])
        }
    }
#endif
