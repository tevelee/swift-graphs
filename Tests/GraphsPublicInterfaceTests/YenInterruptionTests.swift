#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct YenInterruptionTests {
        enum Stop: CaseIterable {
            case first, candidate, selection
        }

        typealias Input = WeightedGraph<Int, UInt>
        typealias View = CancellableGraphView<Input>

        @Test(arguments: Stop.allCases, [false, true])
        func cancellationDuringRanking(stop: Stop, eager: Bool) async {
            await Task {
                let input = Input {
                    (0, 1, 1)
                    (1, 2, 1)
                    (0, 2, 3)
                }
                let completed = try? input.withTaskCancellation { graph in
                    var events: [Stop] = []
                    let cost = CostDefinition<View, UInt> { edge, graph in
                        #expect(!Task.isCancelled)
                        return graph.destination(of: edge) == 2 && graph.source(of: edge) == 0 ? 3 : 1
                    }
                    let strategy = Yen<View, UInt>(weight: cost).observing { event in
                        switch event {
                            case .pathFound: events.append(.first)
                            case .candidateAdded: events.append(.candidate)
                            case .pathSelected: events.append(.selection)
                        }
                        if events.last == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    if eager {
                        let paths = graph.kShortestPaths(from: 0, to: 2, k: 3, using: strategy)
                        #expect(paths.isEmpty)
                    } else {
                        let paths = graph.allPaths(from: 0, to: 2, using: strategy)
                        #expect(paths.map(\.vertices) == (stop == .first ? [] : [[0, 1, 2]]))
                    }
                    #expect(events.last == stop)
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test func aSingleEdgeHasNoFurtherPrefixToPrice() {
            let input = Input { (0, 1, 1) }
            var reads = 0
            let cost = CostDefinition<Input, UInt> { _, _ in
                reads += 1
                return 1
            }
            let iterator = input.allPaths(from: 0, to: 1, using: .yen(weight: cost)).makeIterator()
            #expect(iterator.next()?.vertices == [0, 1])
            let afterFirst = reads
            #expect(iterator.next() == nil)
            #expect(reads == afterFirst)
        }
    }
#endif
