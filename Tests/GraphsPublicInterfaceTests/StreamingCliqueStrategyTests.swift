import Graphs
import Testing

struct StreamingCliqueStrategyTests {
    private typealias Network = InlineGraph<Int, SimpleEdge<Int>>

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
        let strategy = Saved<Network>(groups: groups).observing { events.append($0) }
        let stream = strategy.maximalCliques(in: graph)
        #expect(events.isEmpty)
        #expect(Array(stream.prefix(1)) == [[2, 3]])
        #expect(events == [0])
        events = []
        #expect(strategy.cliques(in: graph).cliques == groups)
        #expect(events == [0, 1])
        #expect(Array(stream) == groups)
        #expect(events == [0, 1, 0, 1])

        #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
            events = []
            #expect(Array(graph.maximalCliques(using: strategy).prefix(1)) == [[2, 3]])
            #expect(graph.cliques(using: strategy).cliques == groups)
            #expect(events == [0, 0, 1])
        #endif
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        private struct Specialized: MaximalCliqueSequenceAlgorithm {
            typealias Graph = Network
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
    #endif

    @Test func cancellationDiscardsThePrefixAndStopsRequestingCliques() async throws {
        try await Task {
            let graph = InlineGraph(edges: [(1, 2), (2, 3), (3, 4)])
            let checked = try graph.withTaskCancellation { $0 }
            let groups = [[1, 2], [2, 3], [3, 4]]
            var events: [Int] = []
            let strategy = Saved<CancellableGraphView<Network>>(groups: groups).observing { index in
                events.append(index)
                if index == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            }
            #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
                let result = checked.cliques(using: strategy)
            #else
                let result = strategy.cliques(in: checked)
            #endif
            #expect(events == [0, 1])
            #expect(result.cliques.isEmpty)
            #expect(Saved(groups: groups).cliques(in: graph).cliques == groups)
        }.value
    }
}
