#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Graphs
    import Testing

    struct StreamingCliqueStrategyTests {
        private struct Saved<G: IncidenceGraph & VertexListGraph>: MaximalCliqueSequenceAlgorithm where G.VertexDescriptor: Hashable {
            typealias Graph = G
            typealias Event = Int
            let groups: [[G.VertexDescriptor]]

            func maximalCliques(in graph: G) -> AlgorithmResults<[G.VertexDescriptor], Int> {
                AlgorithmResults { observation in
                    var iterator = groups.enumerated().makeIterator()
                    return AnyIterator {
                        guard let (index, group) = iterator.next() else { return nil }
                        observation?.receive(index)
                        return group
                    }
                }
            }
        }

        @Test func aStreamAlsoSuppliesTheCollectedResult() {
            let graph = InlineGraph(edges: [(1, 2), (2, 3)])
            let groups = [[2, 3], [1, 2]]
            var events: [Int] = []
            let strategy = Saved<InlineGraph<Int, SimpleEdge<Int>>>(groups: groups).observing { events.append($0) }
            let stream = graph.maximalCliques(using: strategy)
            #expect(events.isEmpty)
            #expect(Array(stream.prefix(1)) == [[2, 3]])
            #expect(events == [0])
            events = []
            #expect(graph.cliques(using: strategy).cliques == groups)
            #expect(events == [0, 1])
            #expect(Array(stream) == groups)
            #expect(events == [0, 1, 0, 1])
        }

        private struct Specialized: MaximalCliqueSequenceAlgorithm {
            typealias Graph = InlineGraph<Int, SimpleEdge<Int>>
            typealias Event = String

            func maximalCliques(in graph: Graph) -> AlgorithmResults<[Int], String> {
                AlgorithmResults { observation in
                    observation?.receive("stream")
                    return AnyIterator([[1, 2]].makeIterator())
                }
            }

            func cliques(in graph: Graph, observation: AlgorithmObservation<String>?) -> CliqueDetectionResult<Int> {
                observation?.receive("collected")
                return CliqueDetectionResult(cliques: [[1, 2]])
            }
        }

        @Test func anObservedStrategyCanSpecializeCollection() {
            let graph = InlineGraph(edges: [(1, 2)])
            var events: [String] = []
            let strategy = Specialized().observing { events.append($0) }
            #expect(graph.cliques(using: strategy).cliques == [[1, 2]])
            #expect(Array(graph.maximalCliques(using: strategy)) == [[1, 2]])
            #expect(events == ["collected", "stream"])
        }

        @Test func cancellationDiscardsThePrefixAndStopsRequestingCliques() async throws {
            try await Task {
                let graph = InlineGraph(edges: [(1, 2), (2, 3), (3, 4)])
                let checked = try graph.withTaskCancellation { $0 }
                let groups = [[1, 2], [2, 3], [3, 4]]
                var events: [Int] = []
                let result = checked.cliques(
                    using: Saved(groups: groups).observing { index in
                        events.append(index)
                        if index == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                )
                #expect(events == [0, 1])
                #expect(result.cliques.isEmpty)
                #expect(graph.cliques(using: Saved(groups: groups)).cliques == groups)
            }.value
        }
    }
#endif
