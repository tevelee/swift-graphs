#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct TransitiveReductionTests {
        @Test func dependenciesImpliedByOthersAreHidden() throws {
            let graph = InlineGraph(edges: [("App", "Log"), ("App", "UI"), ("UI", "Core"), ("App", "Core"), ("Core", "Log")])
            let reduced = try #require(graph.transitiveReduction())
            #expect(reduced.edges().map { [$0.source, $0.destination] } == [["App", "UI"], ["UI", "Core"], ["Core", "Log"]])
            #expect(Set(reduced.vertices()) == ["App", "Log", "UI", "Core"])
        }

        @Test func oneOfSeveralParallelEdgesRemains() throws {
            var graph = KeyedGraph<String, Int, String>()
            graph["a"] = 1
            graph["b"] = 2
            graph.addEdge(from: "a", to: "b", value: "first")
            graph.addEdge(from: "a", to: "b", value: "second")
            let reduced = try #require(graph.transitiveReduction())
            #expect(reduced.edges().map { graph[$0] } == ["first"])
        }

        /// Edges of an inline graph are values, so hiding one of two equal edges would hide both.
        @Test func equalEdgesStayVisible() throws {
            let graph = InlineGraph(edges: [("a", "b"), ("a", "b")])
            let reduced = try #require(graph.transitiveReduction())
            #expect(reduced.reachableVertices(from: "a") == ["a", "b"])
        }

        @Test func cyclicGraphsHaveNoUniqueReduction() {
            #expect(InlineGraph(edges: [("a", "b"), ("b", "a")]).transitiveReduction() == nil)
        }

        /// On an acyclic graph the reduction keeps reachability, and dropping any further edge would lose some.
        @Test func reductionIsTheSmallestGraphWithTheSameReachability() throws {
            for graph in smallAcyclicGraphs(vertexCount: 5) {
                let reduced = try #require(graph.transitiveReduction())
                let order = graph.topologicalSort(using: .dfs())
                let cached = try #require(order.transitiveReduction(in: graph))
                let chosen = try #require(graph.transitiveReduction(using: .dfs()))
                #expect(Set(cached.edges()) == Set(reduced.edges()))
                #expect(Set(chosen.edges()) == Set(reduced.edges()))
                for vertex in 0 ..< 5 {
                    #expect(reduced.reachableVertices(from: vertex) == graph.reachableVertices(from: vertex), "\(graph.edges())")
                }
                for edge in reduced.edges() {
                    let without = reduced.filterEdges { $0 != edge }
                    #expect(!without.reachableVertices(from: edge.source).contains(edge.destination), "\(edge) in \(graph.edges())")
                }
            }
        }
    }
#endif
