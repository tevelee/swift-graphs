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

        private final class Arc: EdgeProtocol, Hashable {
            let source: Int
            let target: Int
            var reads = 0

            init(_ source: Int, _ target: Int) {
                self.source = source
                self.target = target
            }

            var destination: Int {
                reads += 1
                return target
            }

            static func == (lhs: Arc, rhs: Arc) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
        }

        @Test func pathDestinationsAreReadOnlyDuringTheSort() throws {
            let edges = (0 ..< 128).map { Arc($0, $0 + 1) }
            let graph = InlineGraph(edges: edges)
            for edge in edges { edge.reads = 0 }
            let reduced = try #require(graph.transitiveReduction())
            #expect(edges.allSatisfy { $0.reads == 1 })
            #expect(Array(reduced.edges()) == edges)
        }

        @Test func interleavedParallelGroupsKeepOnlyTheFirstEssentialDescriptors() throws {
            let first = Arc(0, 1)
            let second = Arc(0, 2)
            let redundant = Arc(0, 3)
            let onward = Arc(1, 3)
            let graph = InlineGraph(edges: [
                redundant, second, first, Arc(0, 1), Arc(0, 2), redundant, first, second, Arc(0, 3), onward,
            ])
            let expected = [second, first, first, second, onward]
            let reduced = try #require(graph.transitiveReduction())
            #expect(Array(reduced.edges()) == expected)
            let prioritized = graph.topologicalSort(using: .kahn().prioritizing(by: >))
            let cached = try #require(prioritized.transitiveReduction(in: graph))
            #expect(Array(cached.edges()) == expected)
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
