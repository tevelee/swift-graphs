#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct SpanningResultTests {
        private func componentCount<F: Forest & VertexListGraph & EdgeListGraph>(_ graph: F) -> Int { graph.treeCount }

        private func links<T: Tree & EdgeListGraph>(_ tree: T) -> Int { tree.edgeCount }

        @Test func aTreeIsImmediatelyNavigableFromEitherEnd() throws {
            let roads = WeightedGraph<String, Int> {
                ("B", "A", 3)
                ("B", "C", 2)
                ("A", "C", 9)
            }.undirected()
            let tree = try #require(roads.minimumSpanningTree(weight: .value))
            #expect(links(tree) == 2 && componentCount(tree) == 1)
            #expect(tree.totalWeight == 5)
            let trip = try #require(tree.path(from: "C", to: "A"))
            #expect(trip.vertices == ["C", "B", "A"])
            #expect(trip.edges.map { tree[$0] } == [2, 3])
            #expect(tree.path(from: "missing", to: "missing") == nil)
            #expect(tree.rooted(at: "C")?.parent(of: "B") == "C")
            #expect(tree.edge(from: "A", to: "C") == nil)
            #expect(tree.inDegree(of: "B") == 2)
        }

        @Test func aCustomStrategyCanReturnOnlyAnAcyclicSelection() throws {
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
            let edges = Array(graph.edges())
            let forest = try #require(MinimumSpanningForest(in: graph, vertices: 0 ... 2, edges: [edges[0]], totalWeight: 3))
            #expect(componentCount(forest) == 2 && forest.totalWeight == 3)
            #expect(MinimumSpanningForest(in: graph, vertices: 0 ... 2, edges: edges, totalWeight: 9) == nil)
            #expect(MinimumSpanningForest(in: graph, vertices: [0], edges: [edges[0]], totalWeight: 3) == nil)
            #expect(MinimumSpanningForest(in: graph, vertices: 0 ... 2, edges: [edges[0], edges[0]], totalWeight: 6) == nil)
        }

        @Test func everyStrategyKeepsIsolatesAndRejectsDisconnectedTrees() throws {
            let graph = WeightedGraph<Int, Int>(vertices: [0, 1, 2]) { (1, 0, 4) }.undirected()
            #expect(graph.minimumSpanningTree(weight: .value) == nil)
            #expect(graph.minimumSpanningTree(using: .prim(weight: .value)) == nil)
            #expect(graph.minimumSpanningTree(using: .boruvka(weight: .value)) == nil)
            for forest in [
                graph.minimumSpanningForest(weight: .value),
                graph.minimumSpanningForest(using: .prim(weight: .value)),
                graph.minimumSpanningForest(using: .boruvka(weight: .value)),
            ] {
                #expect(componentCount(forest) == 2)
                #expect(forest.totalWeight == 4 && forest.contains(vertex: 2))
                #expect(forest.outDegree(of: 2) == 0)
                #expect(forest.rootedForest()?.map(\.vertexCount) == [2, 1])
                #expect(forest.path(from: 0, to: 2) == nil)
                #expect(forest.path(from: 0, to: 1)?.edges.map { forest[$0] } == [4])
            }
            let single = try #require(graph.minimumSpanningTree(using: .prim(weight: .value).startingAt(2)))
            #expect(links(single) == 0 && single.totalWeight == 0)
            #expect(single.path(from: 2, to: 2)?.vertices == [2])
        }
    }
#endif
