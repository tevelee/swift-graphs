#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import Testing

    @testable import Graphs

    struct PlanarPropertyAlgorithmTests {

        // MARK: - Test Graphs

        func createPlanarGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // Create a planar graph (square with diagonal)
            graph.addEdge(from: a, to: b) { $0.label = "AB" }
            graph.addEdge(from: b, to: c) { $0.label = "BC" }
            graph.addEdge(from: c, to: d) { $0.label = "CD" }
            graph.addEdge(from: d, to: a) { $0.label = "DA" }
            graph.addEdge(from: a, to: c) { $0.label = "AC" }

            return graph
        }

        func createNonPlanarGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            let e = graph.addVertex { $0.label = "E" }

            // Create K₅ (complete graph on 5 vertices) - non-planar
            graph.addEdge(from: a, to: b) { $0.label = "AB" }
            graph.addEdge(from: a, to: c) { $0.label = "AC" }
            graph.addEdge(from: a, to: d) { $0.label = "AD" }
            graph.addEdge(from: a, to: e) { $0.label = "AE" }
            graph.addEdge(from: b, to: c) { $0.label = "BC" }
            graph.addEdge(from: b, to: d) { $0.label = "BD" }
            graph.addEdge(from: b, to: e) { $0.label = "BE" }
            graph.addEdge(from: c, to: d) { $0.label = "CD" }
            graph.addEdge(from: c, to: e) { $0.label = "CE" }
            graph.addEdge(from: d, to: e) { $0.label = "DE" }

            return graph
        }

        func createK33Graph() -> AdjacencyList {
            var graph = AdjacencyList()
            let a1 = graph.addVertex { $0.label = "A1" }
            let a2 = graph.addVertex { $0.label = "A2" }
            let a3 = graph.addVertex { $0.label = "A3" }
            let b1 = graph.addVertex { $0.label = "B1" }
            let b2 = graph.addVertex { $0.label = "B2" }
            let b3 = graph.addVertex { $0.label = "B3" }

            // Create K₃,₃ (complete bipartite graph) - non-planar
            graph.addEdge(from: a1, to: b1) { $0.label = "A1B1" }
            graph.addEdge(from: a1, to: b2) { $0.label = "A1B2" }
            graph.addEdge(from: a1, to: b3) { $0.label = "A1B3" }
            graph.addEdge(from: a2, to: b1) { $0.label = "A2B1" }
            graph.addEdge(from: a2, to: b2) { $0.label = "A2B2" }
            graph.addEdge(from: a2, to: b3) { $0.label = "A2B3" }
            graph.addEdge(from: a3, to: b1) { $0.label = "A3B1" }
            graph.addEdge(from: a3, to: b2) { $0.label = "A3B2" }
            graph.addEdge(from: a3, to: b3) { $0.label = "A3B3" }

            return graph
        }

        func createEmptyGraph() -> AdjacencyList {
            AdjacencyList()
        }

        func createSingleVertexGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            graph.addVertex { $0.label = "A" }
            return graph
        }

        func createTwoVertexGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            graph.addEdge(from: a, to: b) { $0.label = "AB" }
            return graph
        }

        // MARK: - Core Behavior (Euler Formula)

        @Test func eulerFormulaEmptyGraph() {
            let graph = createEmptyGraph()
            #expect(graph.isPlanar(using: .eulerFormula()))
        }

        @Test func eulerFormulaSingleVertex() {
            let graph = createSingleVertexGraph()
            #expect(graph.isPlanar(using: .eulerFormula()))
        }

        @Test func eulerFormulaTwoVertices() {
            let graph = createTwoVertexGraph()
            #expect(graph.isPlanar(using: .eulerFormula()))
        }

        @Test func eulerFormulaPlanarGraph() {
            let graph = createPlanarGraph()
            #expect(graph.isPlanar(using: .eulerFormula()))
        }

        @Test func eulerFormulaNonPlanarK5() {
            let graph = createNonPlanarGraph()
            #expect(!graph.isPlanar(using: .eulerFormula()))
        }

        @Test func eulerFormulaNonPlanarK33() {
            let graph = createK33Graph()
            #expect(!graph.isPlanar(using: .eulerFormula()))
        }

        // MARK: - Core Behavior (Left-Right)

        @Test func leftRightEmptyGraph() {
            let graph = createEmptyGraph()
            #expect(graph.isPlanar(using: .leftRight()))
        }

        @Test func leftRightSingleVertex() {
            let graph = createSingleVertexGraph()
            #expect(graph.isPlanar(using: .leftRight()))
        }

        @Test func leftRightTwoVertices() {
            let graph = createTwoVertexGraph()
            #expect(graph.isPlanar(using: .leftRight()))
        }

        @Test func leftRightPlanarGraph() {
            let graph = createPlanarGraph()
            #expect(graph.isPlanar(using: .leftRight()))
        }

        @Test func leftRightNonPlanarK5() {
            let graph = createNonPlanarGraph()
            #expect(!graph.isPlanar(using: .leftRight()))
        }

        @Test func leftRightNonPlanarK33() {
            let graph = createK33Graph()
            #expect(!graph.isPlanar(using: .leftRight()))
        }

        @Test func leftRightComposedObservationsReceiveAllEvents() {
            // Need 5+ vertices to bypass the early-return optimization for tiny graphs
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            let e = graph.addVertex { $0.label = "E" }
            graph.addEdge(from: a, to: b) { $0.label = "AB" }
            graph.addEdge(from: b, to: c) { $0.label = "BC" }
            graph.addEdge(from: c, to: d) { $0.label = "CD" }
            graph.addEdge(from: d, to: e) { $0.label = "DE" }
            graph.addEdge(from: e, to: a) { $0.label = "EA" }

            var started1 = 0
            var started2 = 0
            var success1 = 0
            var success2 = 0

            typealias Cases = LeftRightPlanarPropertyAlgorithm<AdjacencyList>.EventCases
            let observed = LeftRightPlanarPropertyAlgorithm<AdjacencyList>()
                .observing(Cases.embeddingStarted) { started1 += 1 }
                .observing(Cases.embeddingSucceeded) { success1 += 1 }
                .observing(Cases.embeddingStarted) { started2 += 1 }
                .observing(Cases.embeddingSucceeded) { success2 += 1 }
            _ = graph.isPlanar(using: observed)

            #expect(started1 == 1)
            #expect(started2 == 1)
            #expect(success1 == 1)
            #expect(success2 == 1)
            #expect(started1 == started2)
            #expect(success1 == success2)
        }

        // MARK: - Algorithm Comparison

        @Test func algorithmConsistency() {
            let planarGraph = createPlanarGraph()
            let nonPlanarGraph = createNonPlanarGraph()
            let k33Graph = createK33Graph()

            // All algorithms should agree on planar graphs
            let planarEuler = planarGraph.isPlanar(using: .eulerFormula())
            let planarLeftRight = planarGraph.isPlanar(using: .leftRight())

            #expect(planarEuler == planarLeftRight)

            // All algorithms should agree on non-planar graphs
            let nonPlanarEuler = nonPlanarGraph.isPlanar(using: .eulerFormula())
            let nonPlanarLeftRight = nonPlanarGraph.isPlanar(using: .leftRight())

            #expect(nonPlanarEuler == nonPlanarLeftRight)

            // K₃,₃ should be detected as non-planar
            let k33Euler = k33Graph.isPlanar(using: .eulerFormula())
            let k33LeftRight = k33Graph.isPlanar(using: .leftRight())

            #expect(k33Euler == k33LeftRight)
        }
    }
#endif
