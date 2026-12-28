#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct DerivedOrderTests {
        private typealias Point = Pair<Int, Int>

        // Vertex enumeration deliberately disagrees with the order of the edge.
        private struct Stage: TopologicallyOrderedGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = SimpleEdge<Int>

            var size = 2
            var readOrder: (Int) -> Void = { _ in }
            var readRow: (Int) -> Void = { _ in }

            func vertices() -> Range<Int> { 0 ..< size }
            var vertexCount: Int { size }
            var topologicalOrder: some BidirectionalCollection<Int> {
                vertices().reversed().lazy.map { vertex in
                    readOrder(vertex)
                    return vertex
                }
            }

            func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] {
                readRow(vertex)
                return vertex == 1 ? [SimpleEdge(source: 1, destination: 0)] : []
            }
            func outDegree(of vertex: Int) -> Int { vertex == 1 ? 1 : 0 }
            func source(of edge: EdgeDescriptor) -> Int? { edge.source }
            func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
        }

        @Test func factorsSupplyTheOrder() {
            func check<G: TopologicallyOrderedGraph>(_ graph: G, paths: Int) where G.VertexDescriptor == Point {
                let expected = [Point(1, 1), Point(1, 0), Point(0, 1), Point(0, 0)]
                #expect(Array(graph.topologicalOrder) == expected)
                #expect(Array(graph.topologicalOrder.reversed()) == expected.reversed())
                #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
                    #expect(graph.pathCounts(from: Point(1, 1))?[Point(0, 0)] == paths)
                #endif
            }
            let stage = Stage()
            check(CartesianProductGraph(left: stage, right: stage), paths: 2)
            check(TensorProductGraph(left: stage, right: stage), paths: 1)
            check(StrongProductGraph(left: stage, right: stage), paths: 3)
            check(LexicographicProductGraph(left: stage, right: stage), paths: 4)
        }

        @Test func ordersAreLazyInBothDirections() {
            var reads = 0
            var rows = 0
            let stage = Stage(size: 1_000, readOrder: { _ in reads += 1 }, readRow: { _ in rows += 1 })
            let order = CartesianProductGraph(left: stage, right: stage).topologicalOrder
            #expect(reads == 0)
            #expect(order.first == Point(999, 999))
            #expect(order.last == Point(0, 0))
            #expect(reads <= 8)
            #expect(rows == 0)
            reads = 0
            let empty = Stage(size: 0)
            #expect(StrongProductGraph(left: stage, right: empty).topologicalOrder.isEmpty)
            #expect(TensorProductGraph(left: empty, right: stage).topologicalOrder.isEmpty)
            #expect(reads == 0)
        }

        @Test func cancellationInOneFactorStopsTheProductPass() async {
            await Task {
                var visited: [Point] = []
                try? Stage().withTaskCancellation { right in
                    let graph = CartesianProductGraph(left: Stage(), right: right)
                    let result: [Point: Int]? = graph.propagated(
                        initial: { point in
                            visited.append(point)
                            withUnsafeCurrentTask { $0?.cancel() }
                            return 1
                        },
                        along: { value, _ in value },
                        combining: +
                    )
                    #expect(result == nil)
                }
                #expect(visited == [Point(1, 1)])
            }.value
        }

        @Test func acyclicityDoesNotRequireAListOfStates() {
            func requireAcyclic<G: DirectedAcyclicGraph>(_ graph: G) {}
            let states = Stage().expanded(initialState: false) { flag, _ in !flag }
            requireAcyclic(states)
            requireAcyclic(CartesianProductGraph(left: states, right: states))
            requireAcyclic(TensorProductGraph(left: states, right: states))
            requireAcyclic(StrongProductGraph(left: states, right: states))
            requireAcyclic(LexicographicProductGraph(left: states, right: Stage()))
        }
    }
#endif
