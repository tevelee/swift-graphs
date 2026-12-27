#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct SimplePathObservationTests {
        @Test func observersSeeEachProposalBeforeTheRule() {
            let graph = InlineGraph(edges: [(0, 1), (0, 2), (0, 3), (2, 0), (2, 4), (2, 3)])
            var order: [String] = []
            let paths = graph.allPaths(
                from: 0,
                to: 3,
                using: .dfs(maxLength: 2)
                    .allowingTraversal { step in
                        order.append("rule \(step.to)")
                        return step.to != 1
                    }
                    .observing { order.append("strategy \($0.to)") }
            ).observing { step in
                order.append("sequence \(step.to)")
                #expect(step.edge.source == step.from && step.edge.destination == step.to)
                #expect(step.depth == (step.from == 0 ? 1 : 2))
                #expect(step.previousEdge == (step.from == 0 ? nil : SimpleEdge(source: 0, destination: 2)))
            }

            var iterator = paths.makeIterator()
            #expect(order.isEmpty)
            #expect(iterator.next()?.vertices == [0, 2, 3])
            // The rule rejects 1. Returning to 0 repeats a vertex and 4 cannot reach 3 within the limit.
            let expected = [1, 2, 3].flatMap { ["strategy \($0)", "sequence \($0)", "rule \($0)"] }
            #expect(order == expected)
            #expect(iterator.next()?.vertices == [0, 3])
            #expect(iterator.next() == nil)
            #expect(order == expected + ["strategy 3", "sequence 3", "rule 3"])
        }

        @Test func aDefaultQueryObservesOnlyItsOwnIterations() {
            let graph = InlineGraph(edges: [(0, 1), (0, 1), (0, 2)])
            let paths = graph.allPaths(from: 0, to: 1)
            var seen: [Int] = []
            let observed = paths.observing { seen.append($0.to) }
            #expect(Array(observed.prefix(1)).count == 1)
            #expect(Array(paths).count == 2)
            #expect(seen == [1])
            #expect(Array(observed).count == 2)
            #expect(seen == [1, 1, 1, 2])
        }

        @Test(arguments: [1, 2])
        func cancellationInAnObserverStopsBeforeTheRule(target: Int) async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1), (1, 2)])
                var calls = 0
                try? graph.withTaskCancellation { input in
                    let paths = input.allPaths(
                        from: 0,
                        to: target,
                        using: .depthFirst().allowingTraversal { _ in
                            Issue.record("Rule ran after cancellation")
                            return true
                        }
                    ).observing { _ in
                        calls += 1
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                    var iterator = paths.makeIterator()
                    #expect(iterator.next() == nil)
                    #expect(iterator.next() == nil)
                }
                #expect(Task.isCancelled && calls == 1)
            }.value
        }
    }
#endif
