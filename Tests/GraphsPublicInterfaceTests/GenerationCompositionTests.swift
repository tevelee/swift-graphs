#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    import Graphs
    import Testing

    @Test func observedGenerationUsesTheSuppliedGeneratorForNewAndExistingGraphs() {
        final class Generator: RandomNumberGenerator {
            var wasUsed = false

            func next() -> UInt64 {
                wasUsed = true
                return 0
            }
        }

        let supplied = Generator()
        var observed = 0
        let algorithm = ErdosRenyi<AdjacencyList>(edgeProbability: 0.5)
            .withGenerator(supplied)
            .observing(ErdosRenyi<AdjacencyList>.EventCases.vertexAdded) { _ in observed += 1 }

        var graph = AdjacencyList.randomGraph(vertexCount: 2, using: algorithm)
        #expect(supplied.wasUsed)
        #expect(observed == 2)
        #expect(graph.vertexCount == 2)

        supplied.wasUsed = false
        var fallback = Generator()
        algorithm.appendRandomGraph(into: &graph, vertexCount: 3, using: &fallback)
        #expect(supplied.wasUsed)
        #expect(!fallback.wasUsed)
        #expect(observed == 5)
        #expect(graph.vertexCount == 5)
    }
#endif
