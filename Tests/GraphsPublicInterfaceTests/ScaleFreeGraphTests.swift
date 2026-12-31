#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    import Graphs
    import Testing

    struct ScaleFreeGraphTests {
        @Test(arguments: [1, 2, 4])
        func eachNewVertexAddsTheseEdges(_ count: Int) {
            let vertices = 50
            let graph = AdjacencyList.randomGraph(vertexCount: vertices, using: .barabasiAlbert(edgesPerVertex: count))
            // The first vertices have fewer earlier ones to join.
            #expect(graph.edgeCount == (0 ..< vertices).reduce(0) { $0 + min($1, count) })
            #expect(graph.vertices().dropFirst(count).allSatisfy { graph.outDegree(of: $0) == count })
        }

        @Test func scaleFreeConvenienceTakesTheSameCount() {
            func generate<G: RandomGraphConstructible>(_ type: G.Type) -> G where G.VertexDescriptor: Hashable {
                G.randomScaleFreeGraph(vertexCount: 10)
            }

            #expect(generate(AdjacencyList.self).edgeCount == 17)
            #expect(AdjacencyList.randomScaleFreeGraph(vertexCount: 10, edgesPerVertex: 1).edgeCount == 9)
        }
    }
#endif
