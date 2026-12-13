#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct TopologicalGenerationsTests {
        @Test func independentWorkSharesAGeneration() {
            var builds = KeyedGraph<String, Int, Int>(vertices: 0 ..< 5) { ["Log", "Core", "Net", "UI", "App"][$0] }
            for (first, then) in [("Log", "Core"), ("Log", "Net"), ("Core", "Net"), ("Core", "UI"), ("Net", "App"), ("UI", "App")] {
                builds.addEdge(from: first, to: then, value: 0)
            }
            #expect(builds.topologicalGenerations() == [["Log"], ["Core"], ["Net", "UI"], ["App"]])
            #expect(builds.topologicalGenerationsResult() == .generations([["Log"], ["Core"], ["Net", "UI"], ["App"]]))
            #expect(builds.reversed().topologicalGenerations() == [["App"], ["Net", "UI"], ["Core"], ["Log"]])
        }

        @Test func isolatedVerticesStartImmediately() {
            let graph = InlineGraph(vertices: ["a", "b", "c"]) { $0 == "c" ? ["b"] : [] }
            #expect(graph.topologicalGenerations() == [["a", "c"], ["b"]])
        }

        @Test func cyclicGraphsHaveNoGenerations() {
            #expect(InlineGraph(edges: [("a", "b"), ("b", "c"), ("c", "b")]).topologicalGenerations() == nil)
        }

        @Test func anEmptyGraphHasNoWork() {
            #expect(InlineGraph<String, SimpleEdge<String>>().topologicalGenerations()?.isEmpty == true)
        }

        /// Each vertex comes directly after the last generation that holds one of its predecessors.
        @Test func everyVertexStartsAsEarlyAsItsPredecessorsAllow() throws {
            for graph in smallAcyclicGraphs(vertexCount: 4) {
                let generations = try #require(graph.topologicalGenerations())
                #expect(generations.flatMap { $0 }.sorted() == [0, 1, 2, 3])
                for (index, generation) in generations.enumerated() {
                    for vertex in generation {
                        let predecessors = graph.edges().filter { $0.destination == vertex }.map(\.source)
                        let latest = predecessors.compactMap { predecessor in generations.firstIndex { $0.contains(predecessor) } }.max()
                        #expect(index == latest.map { $0 + 1 } ?? 0, "\(vertex) in \(graph.edges())")
                    }
                }
            }
        }

        @Test func generationsDistinguishEmptyWorkFromABlockingCycle() {
            let empty = InlineGraph<String, SimpleEdge<String>>()
            #expect(empty.topologicalGenerationsResult() == .generations([]))

            let graph = InlineGraph(edges: [("Core", "UI"), ("UI", "Core"), ("UI", "App")])
            let cycle = graph.topologicalSort(using: .kahn()).cycleVertices
            #expect(Set(cycle) == ["Core", "UI"])
            #expect(graph.topologicalGenerationsResult() == .cycle(cycle))
            #expect(graph.topologicalGenerations() == nil)
            #expect(InlineGraph(edges: [(1, 1)]).topologicalGenerationsResult() == .cycle([1]))
        }
    }
#endif
