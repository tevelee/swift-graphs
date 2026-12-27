#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct OrderedCommunityTests {
        typealias Input = SinglePassColoringTests.Input

        @Test(arguments: [false, true], [false, true])
        func repeatedListingsKeepOneMembershipPerVertex(ordered: Bool, repeatable: Bool) {
            let graph = Input([(2, 0), (0, 2), (3, 1), (1, 3)])
            graph.listing = [2, 0, 2, 4, 3, 1, 0, 4]
            graph.repeatable = repeatable
            let result = ordered ? graph.communities(using: .louvain().ordered(using: .largestDegreeFirst())) : graph.communities()

            #expect(result.communities == [[2, 0], [4], [3, 1]])
            #expect(result.vertexToCommunity == [2: 0, 0: 0, 4: 1, 3: 2, 1: 2])
            #expect(result.modularity == 0.5)
            #expect(graph.listings == 1)
            #expect(graph.rows.sorted() == [0, 1, 2, 3, 4])
        }

        @Test func orderingPreservesOppositeMemoizedRows() {
            let input = Input([(0, 1), (0, 1), (1, 1)])
            let graph = input.undirected().memoized()
            _ = graph.vertexOrder(using: .largestDegreeFirst())
            let incoming = graph.incomingEdges(of: 1)
            #expect(incoming.map(\.base) == [2, 0, 1, 2])
            #expect(incoming.map(\.flipped) == [true, false, false, false])
            #expect(input.rows.sorted() == [0, 1, 2, 3])
            #expect(input.incomingRows.sorted() == [0, 1, 2, 3])
        }

        @Test(arguments: [false, true])
        func orderingAndWeightedMovesShareTheOriginalGraph(repeatListing: Bool) {
            func check(_ order: some VertexOrderingAlgorithm<Input>) {
                // Both pairs have strength four. The bridge has zero strength.
                let graph = Input([(2, 0), (2, 0), (0, 2), (3, 1), (1, 3), (0, 1)])
                graph.repeatListing = repeatListing
                let weights = [1.0, 2, 1, 2, 2, 0]
                var reads: [Int] = []
                let result = graph.communities(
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

        @Test func splitOrientationsSurviveOrderingAndWeightedMoves() {
            typealias View = FilteredGraphView<UndirectedGraphView<Input>>
            func check(_ order: some VertexOrderingAlgorithm<View>) {
                for mask in [1, 5, 21, 31, 63, 85, 255] {
                    func run(_ input: Input) -> (communities: [[Int]], modularity: Double, weights: [Int]) {
                        let graph = input.undirected().filterEdges { edge in
                            mask & (1 << (2 * edge.base + (edge.flipped ? 1 : 0))) != 0
                        }
                        var weights: [Int] = []
                        let result = graph.communities(
                            using: .louvain().ordered(using: order).weighted(
                                by: .init { edge, _ in
                                    weights.append(2 * edge.base + (edge.flipped ? 1 : 0))
                                    return 1
                                }
                            )
                        )
                        return (result.communities, result.modularity, weights)
                    }
                    let arcs = [(0, 1), (1, 2), (2, 0), (1, 1)]
                    let reference = Input(arcs)
                    reference.repeatable = true
                    let expected = run(reference)
                    let input = Input(arcs)
                    let result = run(input)
                    #expect(result.weights.sorted() == (0 ..< 8).filter { mask & (1 << $0) != 0 })
                    #expect(result.weights == expected.weights)
                    #expect(result.communities == expected.communities)
                    #expect(result.modularity == expected.modularity)
                    #expect(input.listings == 1)
                    #expect(input.rows.sorted() == [0, 1, 2, 3])
                    #expect(input.incomingRows.sorted() == [0, 1, 2, 3])
                }
            }
            check(.largestDegreeFirst())
            check(.smallestLastVertex())
            check(.reverseCuthillMcKee())
        }

        private struct Custom: VertexOrderingAlgorithm {
            let input: Input

            func vertexOrder(in graph: Input, observation: AlgorithmObservation<Int>?) -> [Int] {
                #expect(graph === input)
                return Array(graph.vertices()).reversed()
            }
        }

        @Test func aCustomStrategyStillReceivesTheOriginalGraph() {
            let graph = Input([(2, 0), (0, 2), (3, 1), (1, 3)])
            graph.repeatable = true
            var moved: [Int] = []
            let result = graph.communities(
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
            let result = graph.communities(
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

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension OrderedCommunityTests {
        @Test(arguments: [0, 4])
        func orderedQueriesRespectCacheCapacityAndInvalidation(capacity: Int) {
            let input = Input([(0, 1)])
            input.repeatable = true
            let graph = input.undirected().memoized(capacity: capacity)
            _ = graph.vertexOrder(using: .largestDegreeFirst())
            let reads = input.rows.count
            #expect(graph.outgoingEdges(of: 0).count == 1)
            #expect(input.rows.count == reads + (capacity == 0 ? 1 : 0))
            graph.invalidate()
            #expect(graph.outgoingEdges(of: 0).count == 1)
            #expect(input.rows.count == reads + (capacity == 0 ? 2 : 1))
        }

        @Test func orderedQueriesWarmTheOriginalMemoizedGraph() {
            let input = Input([(0, 1), (1, 2), (2, 0), (1, 1)])
            input.repeatListing = true
            let graph = input.undirected().memoized()
            let copy = graph
            for _ in 0 ..< 2 {
                let coloring = graph.coloring(using: .greedy().ordered(using: .largestDegreeFirst()))
                #expect(!coloring.isProper)
                #expect(coloring.colorCount == 3)
                var weights: [Int] = []
                _ = copy.communities(
                    using: .louvain().ordered(using: .smallestLastVertex()).weighted(
                        by: .init { edge, _ in
                            weights.append(edge.base)
                            return 1
                        }
                    )
                )
                #expect(weights.sorted() == [0, 0, 1, 1, 2, 2, 3, 3])
            }
            #expect(input.rows.sorted() == [0, 1, 2, 3])
            #expect(input.incomingRows.sorted() == [0, 1, 2, 3])
        }
    }
#endif
