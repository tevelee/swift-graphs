#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Graphs
    import Testing

    struct CliqueCancellationTests {
        private final class Input: IncidenceGraph, VertexListGraph {
            var calls: [String] = []
            let stop: String

            init(stop: String) { self.stop = stop }

            func record(_ call: String) {
                calls.append(call)
                if call == stop { withUnsafeCurrentTask { $0?.cancel() } }
            }

            func vertices() -> [Int] {
                record("vertices")
                return [0, 1, 2]
            }

            func outgoingEdges(of vertex: Int) -> [Int] {
                record("row")
                return vertex == 2 ? [] : [vertex]
            }

            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? {
                record("endpoint")
                return 1 - edge
            }
        }

        @Test(arguments: ["before", "vertices", "row", "endpoint", "start", "pivot", "found", "backtrack"], [false, true])
        func eagerSearchDiscardsInterruptedResults(stop: String, reciprocal: Bool) async {
            await Task {
                let input = Input(stop: stop)
                let result = try? input.withTaskCancellation { graph in
                    input.record("before")
                    let search = BronKerboschCliqueDetectionAlgorithm<CancellableGraphView<Input>>()
                    let configured = reciprocal ? search.requiringReciprocalEdges() : search
                    let result = graph.findCliques(
                        using: configured.observing { event in
                            switch event {
                                case .cliqueExplorationStarted: input.record("start")
                                case .pivotChosen: input.record("pivot")
                                case .cliqueFound: input.record("found")
                                case .cliqueBacktracked: input.record("backtrack")
                            }
                        }
                    )
                    #expect(result.cliques.isEmpty)
                    return result
                }
                #expect(result == nil)
                #expect(input.calls.last == stop && input.calls.filter { $0 == stop }.count == 1)
                #expect(input.findCliques().cliques == [[0, 1], [2]])
            }.value
        }

        @Test func boundSearchDropsCliquesCollectedBeforeCancellation() async {
            await Task {
                let input = Input(stop: "backtrack")
                _ = try? input.withTaskCancellation { graph in
                    let result = BronKerboschCliqueDetection(on: graph).findCliques(
                        observation: .init { event in
                            if case .cliqueBacktracked = event { input.record("backtrack") }
                        }
                    )
                    #expect(result.cliques.isEmpty)
                }
                #expect(input.calls.last == "backtrack")
            }.value
        }

        @Test(arguments: [false, true])
        func cancellingDiscoverySuppressesThePendingClique(required: Bool) async {
            await Task {
                let input = Input(stop: "found")
                _ = try? input.withTaskCancellation { graph in
                    let search = BronKerboschCliqueDetectionAlgorithm<CancellableGraphView<Input>>()
                    let iterator = graph.maximalCliques(using: required ? search.containing(2) : search)
                        .observing { if case .cliqueFound = $0 { input.record("found") } }
                        .makeIterator()
                    #expect(iterator.next() == nil)
                    #expect(iterator.next() == nil)
                }
                #expect(input.calls.last == "found")
            }.value
        }

        @Test func cancellationBetweenRequestsSkipsThePendingBacktrack() async {
            await Task {
                let input = Input(stop: "between")
                _ = try? input.withTaskCancellation { graph in
                    let iterator = graph.maximalCliques().observing { _ in input.record("event") }.makeIterator()
                    #expect(iterator.next() == [0, 1])
                    input.record("between")
                    #expect(iterator.next() == nil)
                    #expect(iterator.next() == nil)
                }
                #expect(input.calls.last == "between")
            }.value
        }
    }
#endif
