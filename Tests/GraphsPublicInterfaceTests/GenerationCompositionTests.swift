#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    import Graphs
    import Testing

    @Test func randomModelsAppendToAConfiguredView() throws {
        enum Toll: EdgeProperty { static let defaultValue = 0 }

        func append<G>(_ model: some RandomGraphAlgorithm<G>, to graph: inout G) {
            var generator = SystemRandomNumberGenerator()
            model.appendRandomGraph(into: &graph, vertexCount: 4, using: &generator)
        }

        func appendModels<G: MutableGraph>(to graph: inout G) where G.VertexDescriptor: Hashable {
            append(.erdosRenyi(edgeProbability: 1), to: &graph)
            append(.independentEdges { _, _ in 1 }, to: &graph)
            append(.wattsStrogatz(averageDegree: 2, rewiringProbability: 0), to: &graph)
        }

        var roads = AdjacencyList().withEdgeProperty(for: Toll.self) { _, _ in 5 }
        let start = roads.addVertex()
        let end = roads.addVertex()
        let added = roads.addEdge(from: start, to: end)
        let original = try #require(added)
        appendModels(to: &roads)
        #expect(roads.vertexCount == 14)
        #expect(roads.edgeCount == 17)

        append(.barabasiAlbert(edgesPerVertex: 1), to: &roads)
        #expect(roads.vertexCount == 18)
        #expect(roads.edgeCount == 20)
        #expect(roads.edge(from: start, to: end) == original)
        #expect(roads.edges().allSatisfy { roads[$0][Toll.self] == 5 })
    }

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
