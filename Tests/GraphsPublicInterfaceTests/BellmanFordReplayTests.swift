#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct BellmanFordReplayTests {
        private final class Line: BidirectionalGraph, VertexListGraph, EdgeListGraph {
            let listing = AnyIterator([0].makeIterator())
            let edgeCount = 1
            func outDegree(of vertex: Int) -> Int { vertex == 1 ? 1 : 0 }
            var target = 0
            var cancelAtSource = false
            var destinations = 0
            func vertices() -> [Int] { [0, 1] }
            func edges() -> AnyIterator<Int> { listing }
            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> { vertex == 1 ? listing : AnyIterator { nil } }
            func incomingEdges(of vertex: Int) -> [Int] { vertex == target ? [0] : [] }
            func source(of edge: Int) -> Int? {
                if cancelAtSource { withUnsafeCurrentTask { $0?.cancel() } }
                return 1
            }
            func destination(of edge: Int) -> Int? {
                destinations += 1
                return target
            }
        }

        @Test func laterSourcesSeeTheSameEdges() {
            let table = Line().shortestPathsForAllPairs(using: .bellmanFord(weight: .uniform(1)).allPairs())
            #expect(table.distance(from: 1, to: 0) == .finite(1))
            let rows = Array(Line().undirected().shortestPathRows(using: .bellmanFord(weight: .uniform(1))))
            #expect(rows.first?.distance(to: 1) == .finite(1))
            #expect(rows.last?.distance(to: 0) == .finite(1))
        }

        @Test func laterNegativeCycleInvalidatesTheTable() {
            let graph = Line()
            graph.target = 1
            let table = graph.shortestPathsForAllPairs(using: .bellmanFord(weight: .uniform(-1)).allPairs())
            #expect(table.distances.isEmpty && table.predecessors.isEmpty)
        }

        @Test func cancelledSourceStopsArcCapture() async {
            await Task {
                let graph = Line()
                graph.cancelAtSource = true
                _ = try? graph.withTaskCancellation { view in
                    let table = view.shortestPathsForAllPairs(using: .bellmanFord(weight: .uniform(1)).allPairs())
                    #expect(table.distances.isEmpty)
                }
                #expect(Task.isCancelled && graph.destinations == 0)
            }.value
        }
    }
#endif
