#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct CondensationTests {
        @Test func eachCyclicClusterBecomesOneVertex() throws {
            let imports = InlineGraph(edges: [
                ("App", "Feed"), ("Feed", "Profile"), ("Profile", "Feed"), ("App", "Profile"), ("Feed", "Core"), ("Profile", "Core"),
            ])
            let clusters = imports.components.condensation()

            let members = clusters.vertices().compactMap { clusters[$0] }.map(Set.init)
            #expect(Set(members) == [["App"], ["Feed", "Profile"], ["Core"]])

            let feed = try #require(clusters.vertices().first { clusters[$0]?.contains("Feed") == true })
            let intoFeed = try #require(clusters.incomingEdges(of: feed).first)
            #expect(clusters.inDegree(of: feed) == 1)
            #expect(Set(clusters[intoFeed]) == [.init(source: "App", destination: "Feed"), .init(source: "App", destination: "Profile")])
        }

        @Test func keysMatchTheComponentsOfTheChosenAlgorithm() {
            let graph = InlineGraph(edges: [("a", "b"), ("b", "a"), ("b", "c"), ("d", "c")])
            let components = graph.components.strong(using: .tarjan())
            let clusters = components.condensation(in: graph)
            let direct = graph.components.condensation(using: .tarjan())
            #expect(clusters.vertices().map { clusters[$0] } == direct.vertices().map { direct[$0] })
            #expect(clusters.vertices().map { clusters[$0] } == components.components)
        }

        /// Covers every directed graph on three vertices, including loops.
        @Test func everyCondensationIsAcyclicAndKeepsEachCrossingEdgeOnce() {
            for graph in smallDirectedGraphs(vertexCount: 3) {
                let clusters = graph.components.condensation()
                #expect(!clusters.isCyclic(), "\(graph.edges())")

                let component = Dictionary(
                    uniqueKeysWithValues: clusters.vertices().flatMap { key in (clusters[key] ?? []).map { ($0, key) } }
                )
                #expect(component.count == 3)
                let crossing = graph.edges().filter { component[$0.source] != component[$0.destination] }
                #expect(Set(clusters.edges().flatMap { clusters[$0] }) == Set(crossing))
                #expect(clusters.edges().reduce(0) { $0 + clusters[$1].count } == crossing.count)
                for edge in clusters.edges() {
                    #expect(clusters.edges(from: edge.source, to: edge.destination).count == 1)
                    #expect(clusters[edge].allSatisfy { component[$0.source] == edge.source && component[$0.destination] == edge.destination })
                }
            }
        }
    }
#endif
