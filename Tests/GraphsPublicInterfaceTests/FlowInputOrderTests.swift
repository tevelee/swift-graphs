#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct FlowInputOrderTests {
        // Town 3 is isolated. The two identical pipes into town 1 each carry
        // two units, and the pipe out of town 1 carries all four.
        private final class Pipes: IncidenceGraph, VertexListGraph, EdgeListGraph {
            let towns = AnyIterator([3, 0, 1, 2, 0].makeIterator())
            let pipes = AnyIterator([1, 0, 0].makeIterator())
            var vertexReads = 0
            var edgeReads = 0
            var rowReads = 0

            var vertexCount: Int { 5 }
            var edgeCount: Int { 3 }
            func vertices() -> AnyIterator<Int> {
                vertexReads += 1
                return towns
            }
            func edges() -> AnyIterator<Int> {
                edgeReads += 1
                return pipes
            }
            func outgoingEdges(of v: Int) -> [Int] {
                rowReads += 1
                return [[0, 0], [1], [], []][v]
            }
            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? { edge + 1 }
        }

        @Test func inspectingTheFlowDoesNotReopenTheInput() {
            func check(_ strategy: some MaximumFlowAlgorithm<Pipes, Int>) {
                let input = Pipes()
                let result = strategy.maximumFlow(from: 0, to: 2, in: input, observation: nil)
                #expect(result.flowValue == 4)
                for _ in 0 ..< 2 {
                    #expect(result.saturatedEdges(in: input) == [1, 0, 0])
                    let residual = result.residualGraph(in: input)
                    #expect(Array(residual.vertices()) == [3, 0, 1, 2])
                    #expect(residual.edgeCount == 2)
                    for pipe in 0 ..< 2 {
                        let reverse = residual.edges(from: pipe + 1, to: pipe).map { residual[$0] }
                        #expect(reverse.map(\.original) == [pipe])
                        #expect(reverse.map(\.capacity) == [4])
                        #expect(reverse.map(\.isReverse) == [true])
                    }
                }
                #expect(input.vertexReads == 1)
                #expect(input.edgeReads == 1)
                #expect(input.rowReads == 0)
            }
            let capacity = CostDefinition<Pipes, Int> { edge, _ in edge == 1 ? 4 : 2 }
            check(.edmondsKarp(capacity: capacity))
            check(.dinic(capacity: capacity))
            check(.fordFulkerson(capacity: capacity).augmentingPaths(using: .dfs()))
        }

        @Test func aTerminalOutsideTheListingStaysOutOfTheResidualGraph() {
            let input = Pipes()
            let capacity = CostDefinition<Pipes, Int>.uniform(1)
            let result = Dinic(capacity: capacity).maximumFlow(from: 9, to: 2, in: input)
            #expect(result.flowValue == 0)
            let residual = result.residualGraph(in: input)
            #expect(Array(residual.vertices()) == [3, 0, 1, 2])
            #expect(residual.edgeCount == 2)
            #expect(input.vertexReads == 1)
            #expect(input.edgeReads == 1)
        }
    }
#endif
