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
            var vertexList = [0, 1]
            var opened: [Int] = []
            func vertices() -> [Int] { vertexList }
            func edges() -> AnyIterator<Int> { listing }
            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
                opened.append(vertex)
                return vertex == 1 ? listing : AnyIterator { nil }
            }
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
            let table = Line().shortestPathsForAllPairs(repeating: .bellmanFord(weight: .uniform(1)))
            #expect(table.distance(from: 1, to: 0) == .finite(1))
            let rows = Array(Line().undirected().lazy.shortestPathsForAllPairs(repeating: .bellmanFord(weight: .uniform(1))))
            #expect(rows.first?.distance(to: 1) == .finite(1))
            #expect(rows.last?.distance(to: 0) == .finite(1))
        }

        @Test func repeatedVerticesDoNotMultiplyIncidenceCosts() {
            let line = Line()
            line.vertexList = [0, 1, 0, 2]
            var orientations: [Bool] = []
            let weight = CostDefinition<UndirectedGraphView<Line>, Int>.edge { edge in
                orientations.append(edge.flipped)
                return edge.flipped ? 3 : 1
            }
            let rows = Array(line.undirected().lazy.shortestPathsForAllPairs(repeating: .bellmanFord(weight: weight)))
            #expect(rows.map(\.source) == line.vertexList)
            #expect(rows.map { $0.distance(to: 1) } == [.finite(3), .finite(0), .finite(3), .infinite])
            #expect(rows[1].distance(to: 0) == .finite(1))
            #expect(line.opened == [0, 1, 2])
            #expect(orientations == line.vertexList.flatMap { _ in [true, false] })
        }

        @Test func laterNegativeCycleInvalidatesTheTable() {
            let graph = Line()
            graph.target = 1
            let table = graph.shortestPathsForAllPairs(repeating: .bellmanFord(weight: .uniform(-1)))
            #expect(table.distances.isEmpty && table.predecessors.isEmpty)
        }

        @Test func cancelledSourceStopsArcCapture() async {
            await Task {
                let graph = Line()
                graph.cancelAtSource = true
                _ = try? graph.withTaskCancellation { view in
                    let table = view.shortestPathsForAllPairs(repeating: .bellmanFord(weight: .uniform(1)))
                    #expect(table.distances.isEmpty)
                }
                #expect(Task.isCancelled && graph.destinations == 0)
            }.value
        }
    }
#endif
