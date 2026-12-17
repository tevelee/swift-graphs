#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct MatchingCancellationTests {
        enum Method: CaseIterable, Sendable {
            case hopcroftKarp, hungarian
        }

        private struct Partners: MutablePropertyMap {
            var values: [Int: Int] = [:]
            let step: () -> Void
            subscript(vertex: Int) -> Int? {
                get {
                    step()
                    return values[vertex]
                }
                set {
                    step()
                    values[vertex] = newValue
                }
            }
        }

        private static func jobs() -> BipartiteGraphView<InlineGraph<Int, SimpleEdge<Int>>> {
            let graph = InlineGraph(edges: [(0, 2), (0, 3), (2, 1)])
            return graph.bipartiteView(partition: { $0 < 2 ? .left : .right })!
        }

        // Include cost lookups and all partner map accesses, including during reassignment.
        private static func run<G: BipartiteGraph & VertexListGraph & IncidenceGraph<Int, SimpleEdge<Int>>>(
            _ method: Method,
            in graph: G,
            step: @escaping () -> Void
        ) -> Int {
            var partners = Partners(step: step)
            switch method {
                case .hopcroftKarp:
                    return graph.maximumMatching(storingPartnersIn: &partners, using: .hopcroftKarp().observing { _ in step() })
                case .hungarian:
                    let cost = CostDefinition<G, Int>.edge { _ in
                        step()
                        return 1
                    }
                    return graph.maximumMatching(storingPartnersIn: &partners, using: .hungarian(minimizing: cost).observing { _ in step() })
            }
        }

        @Test(arguments: Method.allCases)
        func cancellationStopsAtEachCallback(_ method: Method) async {
            var callbacks = 0
            let count = Self.run(method, in: Self.jobs()) { callbacks += 1 }
            #expect(count == 2 && callbacks > 0)

            for stop in 0 ..< callbacks {
                await Task {
                    var steps = 0
                    let result = try? Self.jobs().withTaskCancellation { graph in
                        let count = Self.run(method, in: graph) {
                            steps += 1
                            if steps == stop + 1 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                        #expect(count == 0)
                        return count
                    }
                    #expect(result == nil)
                    #expect(steps == stop + 1, "cancelled at callback \(stop + 1)")
                }.value
            }
        }

        @Test(arguments: Method.allCases)
        func plainGraphMatchesToCompletion(_ method: Method) async {
            await Task {
                withUnsafeCurrentTask { $0?.cancel() }
                let count = Self.run(method, in: Self.jobs()) {}
                #expect(count == 2)
            }.value
        }
    }
#endif
