#if FULL_COMPLETIONS
    import CompilationTesting
    import CompletionTesting
    import Foundation
    import Testing

    @Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
    struct FlowCapacityTests {
        @Test func missingCapacity() async {
            await assertCompilation {
                """
                import Graphs
                struct Pipe { let capacity: Int }
                func run(_ pipes: WeightedGraph<Int, Pipe>) {
                    _ = pipes.maximumFlow(from: 0, to: 1, using: .dinic())
                    _ = pipes.maximumFlow(from: 0, to: 1, using: .edmondsKarp())
                    _ = pipes.maximumFlow(from: 0, to: 1, using: .fordFulkerson().augmentingPaths(using: .dfs()))
                }
                func rows<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor: Hashable {
                    _ = graph.maximumFlow(from: 0, to: 1, using: .dinic())
                }
                """
            } diagnostics: {
                """
                import Graphs
                struct Pipe { let capacity: Int }
                func run(_ pipes: WeightedGraph<Int, Pipe>) {
                    _ = pipes.maximumFlow(from: 0, to: 1, using: .dinic())
                                                                  ˄
                                                                  ╰─ error: 'dinic()' is unavailable: Pass 'capacity: .unit' for one unit per edge or 'capacity: .value(…)' to read a field of the stored value.
                    _ = pipes.maximumFlow(from: 0, to: 1, using: .edmondsKarp())
                                                                  ˄
                                                                  ╰─ error: 'edmondsKarp()' is unavailable: Pass 'capacity: .unit' for one unit per edge or 'capacity: .value(…)' to read a field of the stored value.
                    _ = pipes.maximumFlow(from: 0, to: 1, using: .fordFulkerson().augmentingPaths(using: .dfs()))
                                                                  ˄
                                                                  ╰─ error: 'fordFulkerson()' is unavailable: Pass 'capacity: .unit' for one unit per edge or 'capacity: .value(…)' to read a field of the stored value.
                }
                func rows<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor: Hashable {
                    _ = graph.maximumFlow(from: 0, to: 1, using: .dinic())
                                                                  ˄
                                                                  ╰─ error: 'dinic()' is unavailable: Pass 'capacity: .unit' for one unit per edge or 'capacity: .value(…)' to read a field of the stored value.
                }
                """
            }
        }

        @Test func chooseCapacity() async throws {
            let client = """
                import Graphs
                struct Pipe { let capacity: Int }
                func run(_ pipes: WeightedGraph<Int, Pipe>) {
                    _ = pipes.maximumFlow(from: 0, to: 1, using: .1️⃣)
                }
                """
            let choices = try completions(in: client).filter { $0.module == "Graphs" && $0.isStaticMethod }
            for strategy in ["dinic", "edmondsKarp", "fordFulkerson"] {
                for (suffix, reader) in [("()", ".unit"), ("(capacity:)", #".value(\.capacity)"#)] {
                    let name = strategy + suffix
                    let matches = choices.filter { $0.name == name }
                    #expect(matches.count == 1, "\(name)")
                    #expect(matches.first?.documentation?.contains("capacity: " + reader) == true, "\(name)")
                    await assertCompilation(message: name) {
                        client.replacingOccurrences(of: "1️⃣", with: "\(strategy)(capacity: \(reader))")
                    } diagnostics: {
                        ""
                    }
                }
            }
        }

        @Test func unitCapacityDependsOnTheOperation() async throws {
            let client = """
                import Graphs
                func run(_ pipes: WeightedGraph<Int, Int>) {
                    _ = pipes.1️⃣
                }
                """
            let choices = try completions(in: client)
            for (method, arguments) in [
                ("maximumFlow(from:to:using:)", ".dinic(capacity: .unit)"),
                ("minimumCostFlow(from:to:capacity:unitCost:)", "capacity: .uniform(1), unitCost: .value"),
            ] {
                let item = try #require(choices.first { $0.name == method })
                #expect(item.documentation?.contains(arguments) == true)
                let example = method == "maximumFlow(from:to:using:)"
                    ? "maximumFlow(from: 0, to: 1, using: \(arguments))" : "minimumCostFlow(from: 0, to: 1, \(arguments))"
                await assertCompilation(message: method) {
                    client.replacingOccurrences(of: "1️⃣", with: example)
                } diagnostics: {
                    ""
                }
            }
        }

        @Test func storedCapacitiesKeepTheirType() async {
            await assertCompilation {
                """
                import Graphs
                func run<T: AdditiveArithmetic & Comparable>(_ pipes: WeightedGraph<Int, T>) {
                    let dinic = pipes.maximumFlow(from: 0, to: 1, using: .dinic())
                    let _: T = dinic.flowValue
                    let edmondsKarp = pipes.maximumFlow(from: 0, to: 1, using: .edmondsKarp())
                    let _: T = edmondsKarp.flowValue
                    let fordFulkerson = pipes.maximumFlow(from: 0, to: 1, using: .fordFulkerson())
                    let _: T = fordFulkerson.flowValue
                }
                """
            } diagnostics: {
                ""
            }
        }
    }
#endif
