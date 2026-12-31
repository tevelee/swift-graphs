#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import Graphs
    import Testing

    struct PlanarityDecisionTests {
        #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
            @Test(arguments: [Int.max / 3 + 2, Int.max / 3 + 3, Int.max])
            func lazyGridsFitEvenWhenTheEulerBoundExceedsInt(width: Int) {
                let path = GridGraph(width: width, height: 1, allowedDirections: [.right])
                #expect(path.satisfiesPlanarEdgeBound(assumingSimpleGraph: true))
                #expect(path.satisfiesPlanarEdgeBound())

                let isolates = GridGraph(width: width, height: 1, allowedDirections: [])
                #expect(isolates.isPlanar())
            }
        #endif

        @Test func aMinimalNonplanarGraphPassesTheEulerBound() {
            // K₃,₃ is nonplanar, and every proper subgraph of it is planar.
            for omitted in 0 ... 9 {
                var graph = AdjacencyList()
                let vertices = (0 ..< 6).map { _ in graph.addVertex() }
                for index in 0 ..< 9 where index != omitted {
                    graph.addEdge(from: vertices[index / 3], to: vertices[3 + index % 3])
                }
                let planar = omitted < 9
                #expect(graph.satisfiesPlanarEdgeBound())
                #expect(graph.isPlanar() == planar)
                #expect(graph.isPlanar(using: .eulerFormula()) == planar)
            }
        }
    }

    @Test func corePlanarityIncludesWitnesses() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
        guard case .planar = graph.planarEmbedding() else {
            Issue.record("Expected an embedding of the triangle")
            return
        }
        #expect(graph.planarDrawing() != nil)
    }
#endif
