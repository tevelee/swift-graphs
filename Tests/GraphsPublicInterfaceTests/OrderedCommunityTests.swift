#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct OrderedCommunityTests {
        typealias Input = SinglePassColoringTests.Input

        @Test(arguments: [false, true])
        func orderingAndWeightedMovesShareTheOriginalGraph(repeatListing: Bool) {
            func check(_ order: some VertexOrderingAlgorithm<Input>) {
                // Both pairs have strength four. The bridge has zero strength.
                let graph = Input([(2, 0), (2, 0), (0, 2), (3, 1), (1, 3), (0, 1)])
                graph.repeatListing = repeatListing
                let weights = [1.0, 2, 1, 2, 2, 0]
                var reads: [Int] = []
                let result = graph.detectCommunities(
                    using: .louvain().ordered(using: order).weighted(
                        by: .init { edge, original in
                            #expect(original === graph)
                            reads.append(edge)
                            return weights[edge]
                        }
                    ).withResolution(1)
                )
                #expect(result.communities == [[2, 0], [3, 1]])
                #expect(result.modularity == 0.5)
                #expect(graph.listings == 1)
                #expect(graph.rows.sorted() == [0, 1, 2, 3])
                #expect(reads == [0, 1, 2, 5, 3, 4])
            }
            check(.sorted(by: <))
            check(.largestDegreeFirst())
            check(.smallestLastVertex())
            check(.reverseCuthillMcKee())
        }

        private struct Custom: VertexOrderingAlgorithm {
            let input: Input

            func orderVertices(in graph: Input, observation: AlgorithmObservation<Int>?) -> [Int] {
                #expect(graph === input)
                return Array(graph.vertices()).reversed()
            }
        }

        @Test func aCustomStrategyStillReceivesTheOriginalGraph() {
            let graph = Input([(2, 0), (0, 2), (3, 1), (1, 3)])
            graph.repeatable = true
            var moved: [Int] = []
            let result = graph.detectCommunities(
                using: .louvain().ordered(using: Custom(input: graph)).observing { event in
                    if case .vertexMoved(let vertex, _) = event { moved.append(vertex) }
                }
            )
            #expect(moved == [1, 0])
            #expect(result.communities == [[2, 0], [3, 1]])
        }

        @Test func moveOrderAndResultOrderRemainDistinct() {
            let graph = Input([(2, 0), (0, 2), (3, 1), (1, 3)])
            var ordered: [Int] = []
            var moved: [Int] = []
            let result = graph.detectCommunities(
                using: .louvain().ordered(using: .sorted(by: <).observing { ordered.append($0) }).observing { event in
                    if case .vertexMoved(let vertex, _) = event { moved.append(vertex) }
                }
            )
            #expect(ordered == [0, 1, 2, 3])
            #expect(moved == [0, 1])
            #expect(result.communities == [[2, 0], [3, 1]])
            #expect(graph.incomingRows.isEmpty)
        }
    }
#endif
