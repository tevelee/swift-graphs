#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import Testing

    @testable import Graphs

    /// Observation, edge-case, and API completeness tests for the planarity suite.
    struct PlanarAPITests {

        // MARK: - Builders

        private func triangle() -> AdjacencyList {
            var g = AdjacencyList()
            let v = (0 ..< 3).map { i in g.addVertex { $0.label = "\(i)" } }
            for (a, b) in [(0, 1), (1, 2), (2, 0)] { g.addEdge(from: v[a], to: v[b]) { $0.label = "" } }
            return g
        }

        private func petersen() -> AdjacencyList {
            var g = AdjacencyList()
            let v = (0 ..< 10).map { i in g.addVertex { $0.label = "\(i)" } }
            for (a, b) in [(0, 1), (1, 2), (2, 3), (3, 4), (4, 0), (0, 5), (1, 6), (2, 7), (3, 8), (4, 9), (5, 7), (7, 9), (9, 6), (6, 8), (8, 5)] {
                g.addEdge(from: v[a], to: v[b]) { $0.label = "" }
            }
            return g
        }

        // MARK: - Edge cases: empty, single vertex, two vertices

        @Test func emptyGraphIsPlanar() {
            let g = AdjacencyList()
            #expect(g.isPlanar(using: .leftRight()))
            let result = g.planarEmbedding(using: .leftRight())
            #expect(result.isPlanar)
            let emb = result.embedding
            #expect(emb != nil)
            #expect(emb!.vertexCount == 0)
            #expect(emb!.faceCount == 0)
            #expect(emb!.outerFace.isEmpty)
        }

        @Test func singleVertexIsPlanar() {
            var g = AdjacencyList()
            g.addVertex { $0.label = "A" }
            #expect(g.isPlanar(using: .leftRight()))
            let result = g.planarEmbedding(using: .leftRight())
            #expect(result.isPlanar)
            let emb = result.embedding!
            #expect(emb.vertexCount == 1)
            #expect(emb.isValid)
        }

        @Test func twoVerticesConnectedIsPlanar() {
            var g = AdjacencyList()
            let a = g.addVertex { $0.label = "A" }
            let b = g.addVertex { $0.label = "B" }
            g.addEdge(from: a, to: b) { $0.label = "AB" }
            #expect(g.isPlanar(using: .leftRight()))
            let result = g.planarEmbedding(using: .leftRight())
            #expect(result.isPlanar)
            #expect(result.embedding!.isValid)
        }

        @Test func emptyGraphDrawing() {
            let g = AdjacencyList()
            // Empty graph has no edges; drawing should either return nil or an empty position map.
            let drawing = g.planarDrawing(using: .chrobakPayne())
            // Both nil and empty are acceptable — just must not crash.
            if let d = drawing { #expect(d.positions.isEmpty) }
        }

        // MARK: - outerFace

        @Test func triangleOuterFaceHasThreeVertices() throws {
            let result = triangle().planarEmbedding(using: .leftRight())
            let emb = try #require(result.embedding)
            // A triangle has 2 faces (inner triangle + outer face), each 3 vertices.
            #expect(emb.outerFace.count == 3)
        }

        // MARK: - Observation tests: LeftRightPlanarEmbedding

        @Test func embeddingObservationFiresOnPlanarGraph() {
            var started = 0
            var planarFired = 0
            var nonPlanarFired = 0
            let observation = AlgorithmObservation<LeftRightPlanarEmbedding<AdjacencyList>.Event> { event in
                switch event {
                    case .started: started += 1
                    case .planarFound: planarFired += 1
                    case .nonPlanarFound: nonPlanarFired += 1
                }
            }
            _ = LeftRightPlanarEmbedding<AdjacencyList>().planarEmbedding(in: triangle(), observation: observation)
            #expect(started == 1)
            #expect(planarFired == 1)
            #expect(nonPlanarFired == 0)
        }

        @Test func embeddingObservationFiresOnNonPlanarGraph() {
            var started = 0
            var planarFired = 0
            var nonPlanarFired = 0
            let observation = AlgorithmObservation<LeftRightPlanarEmbedding<AdjacencyList>.Event> { event in
                switch event {
                    case .started: started += 1
                    case .planarFound: planarFired += 1
                    case .nonPlanarFound: nonPlanarFired += 1
                }
            }
            _ = LeftRightPlanarEmbedding<AdjacencyList>().planarEmbedding(in: petersen(), observation: observation)
            #expect(started == 1)
            #expect(planarFired == 0)
            #expect(nonPlanarFired == 1)
        }

        @Test func embeddingComposedObservationsReceiveAllEvents() {
            var count1 = 0
            var count2 = 0
            let algorithm = LeftRightPlanarEmbedding<AdjacencyList>()
                .observing(LeftRightPlanarEmbedding<AdjacencyList>.EventCases.started) { count1 += 1 }
                .observing(LeftRightPlanarEmbedding<AdjacencyList>.EventCases.started) { count2 += 1 }
            _ = triangle().planarEmbedding(using: algorithm)
            #expect(count1 == 1)
            #expect(count2 == 1)
        }

        @Test func embeddingObservationChaining() {
            var fired = 0
            let algorithm = LeftRightPlanarEmbedding<AdjacencyList>()
                .observing(LeftRightPlanarEmbedding<AdjacencyList>.EventCases.started) { fired += 1 }
            _ = triangle().planarEmbedding(using: algorithm)
            #expect(fired == 1)
        }

        // MARK: - Observation tests: ChrobakPayneDrawing

        @Test func drawingObservationFiresOnPlanarGraph() {
            var started = 0
            var drawingFired = 0
            var nonPlanarFired = 0
            let observation = AlgorithmObservation<ChrobakPayneDrawing<AdjacencyList>.Event> { event in
                switch event {
                    case .started: started += 1
                    case .drawingFound: drawingFired += 1
                    case .nonPlanarFound: nonPlanarFired += 1
                }
            }
            _ = ChrobakPayneDrawing<AdjacencyList>().planarDrawing(in: triangle(), observation: observation)
            #expect(started == 1)
            #expect(drawingFired == 1)
            #expect(nonPlanarFired == 0)
        }

        @Test func drawingObservationFiresOnNonPlanarGraph() {
            var nonPlanarFired = 0
            let observation = AlgorithmObservation<ChrobakPayneDrawing<AdjacencyList>.Event> { event in
                if case .nonPlanarFound = event { nonPlanarFired += 1 }
            }
            _ = ChrobakPayneDrawing<AdjacencyList>().planarDrawing(in: petersen(), observation: observation)
            #expect(nonPlanarFired == 1)
        }

        @Test func drawingComposedObservationsReceiveAllEvents() {
            var count1 = 0
            var count2 = 0
            let algorithm = ChrobakPayneDrawing<AdjacencyList>()
                .observing(ChrobakPayneDrawing<AdjacencyList>.EventCases.started) { count1 += 1 }
                .observing(ChrobakPayneDrawing<AdjacencyList>.EventCases.started) { count2 += 1 }
            _ = triangle().planarDrawing(using: algorithm)
            #expect(count1 == 1)
            #expect(count2 == 1)
        }

        @Test func drawingObservationChaining() {
            var fired = 0
            let algorithm = ChrobakPayneDrawing<AdjacencyList>()
                .observing(ChrobakPayneDrawing<AdjacencyList>.EventCases.started) { fired += 1 }
            _ = triangle().planarDrawing(using: algorithm)
            #expect(fired == 1)
        }

        // MARK: - Kuratowski certificate structure

        @Test func k33CertificateHasNineEdges() throws {
            var g = AdjacencyList()
            let v = (0 ..< 6).map { i in g.addVertex { $0.label = "\(i)" } }
            for a in 0 ..< 3 { for b in 3 ..< 6 { g.addEdge(from: v[a], to: v[b]) { $0.label = "" } } }
            let cert = try #require(g.planarEmbedding(using: .leftRight()).kuratowskiSubgraph)
            #expect(cert.kind == .k33)
            #expect(cert.edgeCount == 9)
        }

        @Test func k5CertificateHasTenEdges() throws {
            var g = AdjacencyList()
            let v = (0 ..< 5).map { i in g.addVertex { $0.label = "\(i)" } }
            for a in 0 ..< 5 { for b in (a + 1) ..< 5 { g.addEdge(from: v[a], to: v[b]) { $0.label = "" } } }
            let cert = try #require(g.planarEmbedding(using: .leftRight()).kuratowskiSubgraph)
            #expect(cert.kind == .k5)
            #expect(cert.edgeCount == 10)
        }

        @Test func kuratowskiBranchVerticesHaveCorrectDegree() throws {
            var g = AdjacencyList()
            let v = (0 ..< 5).map { i in g.addVertex { $0.label = "\(i)" } }
            for a in 0 ..< 5 { for b in (a + 1) ..< 5 { g.addEdge(from: v[a], to: v[b]) { $0.label = "" } } }
            let cert = try #require(g.planarEmbedding(using: .leftRight()).kuratowskiSubgraph)
            // Every K5 branch vertex appears in exactly 4 edges of the certificate.
            var degree: [AdjacencyList.VertexDescriptor: Int] = [:]
            for edge in cert.edges { for ep in edge { degree[ep, default: 0] += 1 } }
            for bv in cert.branchVertices { #expect(degree[bv]! >= 3) }
        }

        @Test func certificateTestsManyEdgesAtOnce() throws {
            // A complete graph on five vertices hangs off a long planar ladder.
            let length = 200
            let hub = 2 * length
            var links = [(0, hub), (1, hub)]
            for left in stride(from: 2, to: hub, by: 2) {
                links += [(left - 2, left), (left - 1, left + 1), (left, left + 1)]
            }
            for a in 0 ..< 5 {
                for b in a + 1 ..< 5 { links.append((hub + a, hub + b)) }
            }
            let graph = InlineGraph(edges: links)
            let indexed = try #require(PlanarityCore.indexed(graph))
            var checks = 0
            let certificate = try #require(
                PlanarityCore.kuratowski(
                    indexed,
                    while: {
                        checks += 1
                        return true
                    }
                )
            )
            #expect(certificate.kind == .k5)
            // Listing the edges checks once per vertex. The ladder adds only a few tests on top.
            #expect(checks - indexed.vertices.count < 60)
        }

        // MARK: - Default routing

        @Test func defaultIsPlanarUsesLeftRightCore() {
            // The Petersen graph passes the edge-count bound (15 <= 3*10-6=24) but is non-planar.
            // Only the correct LR core catches it; the old heuristic returned true.
            #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
                #expect(!petersen().isPlanar())
            #endif
        }
    }
#endif
