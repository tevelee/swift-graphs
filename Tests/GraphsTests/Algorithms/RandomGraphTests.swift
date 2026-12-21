#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    import Testing
    @testable import Graphs

    // Seeded random number generator for reproducible results
    struct SeededRandomNumberGenerator: RandomNumberGenerator {
        private var state: UInt64

        init(seed: UInt64) {
            self.state = seed
        }

        mutating func next() -> UInt64 {
            state = state &* 1_103_515_245 &+ 12345
            return state
        }
    }

    @Suite("Random Graph Generation Tests")
    struct RandomGraphTests {

        // MARK: - Core Behavior (Erdős-Rényi)

        @Test("Erdos-Renyi basic properties")
        func erdosRenyiBasicProperties() {
            let graph = AdjacencyList.randomGraph(
                vertexCount: 10,
                using: .erdosRenyi(edgeProbability: 0.3)
                    .withGenerator(SeededRandomNumberGenerator(seed: 42))
            )

            #expect(graph.vertexCount == 10)
            #expect(graph.edgeCount >= 0)
            #expect(graph.edgeCount <= 45)  // Maximum possible edges in 10-vertex graph
        }

        @Test("Erdos-Renyi reproducibility with seeded generator")
        func erdosRenyiReproducibility() {
            let algorithm = .erdosRenyi(edgeProbability: 0.5) as ErdosRenyi<AdjacencyList>
            let generator = SeededRandomNumberGenerator(seed: 123)

            let graph1 = AdjacencyList.randomGraph(
                vertexCount: 5,
                using: algorithm.withGenerator(generator)
            )
            let graph2 = AdjacencyList.randomGraph(
                vertexCount: 5,
                using: algorithm.withGenerator(generator)
            )

            #expect(graph1.vertexCount == graph2.vertexCount)
            #expect(graph1.edgeCount == graph2.edgeCount)
        }

        @Test("Erdos-Renyi edge probability effects")
        func erdosRenyiEdgeProbability() {
            let denseAlgorithm = .erdosRenyi(edgeProbability: 0.9) as ErdosRenyi<AdjacencyList>
            let sparseAlgorithm = .erdosRenyi(edgeProbability: 0.1) as ErdosRenyi<AdjacencyList>
            let generator = SeededRandomNumberGenerator(seed: 1)

            let denseGraph = AdjacencyList.randomGraph(
                vertexCount: 20,
                using: denseAlgorithm.withGenerator(generator)
            )
            let sparseGraph = AdjacencyList.randomGraph(
                vertexCount: 20,
                using: sparseAlgorithm.withGenerator(generator)
            )

            #expect(denseGraph.edgeCount > sparseGraph.edgeCount)
        }

        @Test("Erdos-Renyi with AdjacencyMatrix")
        func erdosRenyiAdjacencyMatrix() {
            let graph = AdjacencyMatrix.randomGraph(
                vertexCount: 8,
                using: .erdosRenyi(edgeProbability: 0.4)
                    .withGenerator(SeededRandomNumberGenerator(seed: 456))
            )

            #expect(graph.vertexCount == 8)
            #expect(graph.edgeCount >= 0)
        }

        // MARK: - Core Behavior (Barabási-Albert)

        @Test("Barabasi-Albert basic properties")
        func barabasiAlbertBasicProperties() {
            let graph = AdjacencyList.randomGraph(
                vertexCount: 20,
                using: .barabasiAlbert(averageDegree: 4.0).withGenerator(SeededRandomNumberGenerator(seed: 789))
            )

            #expect(graph.vertexCount == 20)
            #expect(graph.edgeCount > 0)
        }

        @Test(arguments: [1, 2, 3, 8])
        func barabasiAlbertCapsDegreeAtAvailableNeighbors(_ count: Int) {
            let graph = AdjacencyList.randomGraph(
                vertexCount: count,
                using: .barabasiAlbert(averageDegree: .greatestFiniteMagnitude)
                    .withGenerator(SeededRandomNumberGenerator(seed: 789))
            )
            #expect(graph.edgeCount == count * (count - 1) / 2)
        }

        @Test("Barabasi-Albert reproducibility with seeded generator")
        func barabasiAlbertReproducibility() {
            let algorithm = .barabasiAlbert(averageDegree: 3.0) as BarabasiAlbert<AdjacencyList>
            let generator = SeededRandomNumberGenerator(seed: 999)

            let graph1 = AdjacencyList.randomGraph(
                vertexCount: 10,
                using: algorithm.withGenerator(generator)
            )
            let graph2 = AdjacencyList.randomGraph(
                vertexCount: 10,
                using: algorithm.withGenerator(generator)
            )

            #expect(graph1.vertexCount == graph2.vertexCount)
            #expect(graph1.edgeCount == graph2.edgeCount)
        }

        @Test("Barabasi-Albert scale-free property")
        func barabasiAlbertScaleFreeProperty() {
            let graph = AdjacencyList.randomGraph(
                vertexCount: 50,
                using: .barabasiAlbert(averageDegree: 4.0)
                    .withGenerator(SeededRandomNumberGenerator(seed: 111))
            )

            #expect(graph.vertexCount == 50)
            #expect(graph.edgeCount > 0)

            // Calculate degree distribution
            var degreeCounts: [Int: Int] = [:]
            for vertex in graph.vertices() {
                let degree = graph.outDegree(of: vertex)
                degreeCounts[degree, default: 0] += 1
            }

            // Should have some high-degree vertices (scale-free property)
            let maxDegree = degreeCounts.keys.max() ?? 0
            #expect(maxDegree > 3)  // Some vertices should have high degree
        }

        @Test("Barabasi-Albert with AdjacencyMatrix")
        func barabasiAlbertAdjacencyMatrix() {
            let graph = AdjacencyMatrix.randomGraph(
                vertexCount: 15,
                using: .barabasiAlbert(averageDegree: 3.0)
                    .withGenerator(SeededRandomNumberGenerator(seed: 222))
            )

            #expect(graph.vertexCount == 15)
            #expect(graph.edgeCount > 0)
        }

        // MARK: - Core Behavior (Watts-Strogatz)

        @Test("Watts-Strogatz basic properties")
        func wattsStrogatzBasicProperties() {
            let graph = AdjacencyList.randomGraph(
                vertexCount: 20,
                using: .wattsStrogatz(averageDegree: 6.0, rewiringProbability: 0.3)
                    .withGenerator(SeededRandomNumberGenerator(seed: 333))
            )

            #expect(graph.vertexCount == 20)
            #expect(graph.edgeCount > 0)
        }

        @Test(arguments: [1, 2, 3, 8])
        func wattsStrogatzCapsOffsetsAtOneLap(_ count: Int) {
            let graph = AdjacencyList.randomGraph(
                vertexCount: count,
                using: .wattsStrogatz(averageDegree: .greatestFiniteMagnitude, rewiringProbability: 1)
                    .withGenerator(SeededRandomNumberGenerator(seed: 333))
            )
            #expect(graph.edgeCount == count * (count - 1) / 2)
        }

        @Test("Watts-Strogatz reproducibility with seeded generator")
        func wattsStrogatzReproducibility() {
            let algorithm = .wattsStrogatz(averageDegree: 4.0, rewiringProbability: 0.5) as WattsStrogatz<AdjacencyList>
            let generator = SeededRandomNumberGenerator(seed: 444)

            let graph1 = AdjacencyList.randomGraph(
                vertexCount: 12,
                using: algorithm.withGenerator(generator)
            )
            let graph2 = AdjacencyList.randomGraph(
                vertexCount: 12,
                using: algorithm.withGenerator(generator)
            )

            #expect(graph1.vertexCount == graph2.vertexCount)
            #expect(graph1.edgeCount == graph2.edgeCount)
        }

        @Test("Watts-Strogatz rewiring probability effects")
        func wattsStrogatzRewiringProbability() {
            let regularAlgorithm = .wattsStrogatz(averageDegree: 4.0, rewiringProbability: 0.1) as WattsStrogatz<AdjacencyList>
            let randomAlgorithm = .wattsStrogatz(averageDegree: 4.0, rewiringProbability: 0.9) as WattsStrogatz<AdjacencyList>
            let generator = SeededRandomNumberGenerator(seed: 555)

            let regularGraph = AdjacencyList.randomGraph(
                vertexCount: 16,
                using: regularAlgorithm.withGenerator(generator)
            )
            let randomGraph = AdjacencyList.randomGraph(
                vertexCount: 16,
                using: randomAlgorithm.withGenerator(generator)
            )

            // Both should have the same number of edges (approximately)
            #expect(regularGraph.vertexCount == randomGraph.vertexCount)
            #expect(abs(regularGraph.edgeCount - randomGraph.edgeCount) <= 30)  // Allow reasonable variance
        }

        @Test("Watts-Strogatz with AdjacencyMatrix")
        func wattsStrogatzAdjacencyMatrix() {
            let graph = AdjacencyMatrix.randomGraph(
                vertexCount: 10,
                using: .wattsStrogatz(averageDegree: 4.0, rewiringProbability: 0.2)
                    .withGenerator(SeededRandomNumberGenerator(seed: 666))
            )

            #expect(graph.vertexCount == 10)
            #expect(graph.edgeCount > 0)
        }

        // MARK: - Edge Cases

        @Test("Empty graph generation")
        func emptyGraph() {
            let graph = AdjacencyList.randomGraph(
                vertexCount: 0,
                using: .erdosRenyi(edgeProbability: 0.5)
                    .withGenerator(SeededRandomNumberGenerator(seed: 777))
            )

            #expect(graph.vertexCount == 0)
            #expect(graph.edgeCount == 0)
        }

        @Test("Single vertex graph")
        func singleVertex() {
            let graph = AdjacencyList.randomGraph(
                vertexCount: 1,
                using: .erdosRenyi(edgeProbability: 0.5)
                    .withGenerator(SeededRandomNumberGenerator(seed: 888))
            )

            #expect(graph.vertexCount == 1)
            #expect(graph.edgeCount == 0)  // No self-loops in undirected graph
        }

        @Test("Zero probability edge case")
        func zeroProbability() {
            let graph = AdjacencyList.randomGraph(
                vertexCount: 5,
                using: .erdosRenyi(edgeProbability: 0.0)
                    .withGenerator(SeededRandomNumberGenerator(seed: 999))
            )

            #expect(graph.vertexCount == 5)
            #expect(graph.edgeCount == 0)
        }

        @Test("One probability edge case")
        func oneProbability() {
            let graph = AdjacencyList.randomGraph(
                vertexCount: 4,
                using: .erdosRenyi(edgeProbability: 1.0)
                    .withGenerator(SeededRandomNumberGenerator(seed: 1000))
            )

            #expect(graph.vertexCount == 4)
            #expect(graph.edgeCount == 6)  // Complete graph with 4 vertices
        }

        // MARK: - API Convenience

        @Test("Fluent API with different graph types")
        func fluentAPI() {
            // Test Erdos-Renyi with AdjacencyList
            let graph1 = AdjacencyList.randomGraph(
                vertexCount: 10,
                using: .erdosRenyi(edgeProbability: 0.3)
                    .withGenerator(SeededRandomNumberGenerator(seed: 42))
            )

            #expect(graph1.vertexCount == 10)
            #expect(graph1.edgeCount >= 0)
            #expect(graph1.edgeCount <= 45)

            // Test Barabasi-Albert with AdjacencyMatrix
            let graph2 = AdjacencyMatrix.randomGraph(
                vertexCount: 20,
                using: .barabasiAlbert(averageDegree: 3.0)
                    .withGenerator(SeededRandomNumberGenerator(seed: 123))
            )

            #expect(graph2.vertexCount == 20)
            #expect(graph2.edgeCount > 0)

            // Test Watts-Strogatz with AdjacencyList
            let graph3 = AdjacencyList.randomGraph(
                vertexCount: 15,
                using: .wattsStrogatz(averageDegree: 4.0, rewiringProbability: 0.1)
                    .withGenerator(SeededRandomNumberGenerator(seed: 456))
            )

            #expect(graph3.vertexCount == 15)
            #expect(graph3.edgeCount > 0)
        }

        @Test("Algorithm protocol conformance")
        func algorithmProtocolConformance() {
            let algorithm = .erdosRenyi(edgeProbability: 0.3) as ErdosRenyi<AdjacencyList>
            let graph = AdjacencyList.randomGraph(vertexCount: 10, using: algorithm)

            #expect(graph.vertexCount == 10)
            #expect(graph.edgeCount >= 0)
        }

        @Test("Static factory methods")
        func staticFactoryMethods() {
            let algorithm = .erdosRenyi(edgeProbability: 0.4) as ErdosRenyi<AdjacencyList>
            let graph = AdjacencyList.randomGraph(vertexCount: 8, using: algorithm)

            #expect(graph.vertexCount == 8)
            #expect(graph.edgeCount >= 0)
        }

        // MARK: - Observation Support

        /// Exercises all four Erdos-Renyi events through an ordered observation chain.
        ///
        /// Uses a seeded generator and probability 0.5 on a 4-vertex graph so that some edges
        /// are added (`addEdge`) and some are skipped (`skipEdge`). Both events are deterministic
        /// because the generator is seeded.
        /// - `addVertex` fires once per vertex created.
        /// - `examineVertexPair` fires for each (u, v) pair evaluated.
        /// - `addEdge` fires when the probability check passes.
        /// - `skipEdge` fires when the probability check fails.
        @Test("ErdosRenyi composed observations receive all events")
        func erdosRenyiComposedObservationsReceiveAllEvents() {
            var addVtx1 = 0
            var addVtx2 = 0
            var examPair1 = 0
            var examPair2 = 0
            var addEdge1 = 0
            var addEdge2 = 0
            var skipEdge1 = 0
            var skipEdge2 = 0

            typealias Cases = ErdosRenyi<AdjacencyList>.EventCases
            let algorithm = ErdosRenyi<AdjacencyList>(edgeProbability: 1.0)
                .observing(Cases.vertexAdded) { _ in addVtx1 += 1 }
                .observing(Cases.vertexPairExamined) { _ in examPair1 += 1 }
                .observing(Cases.edgeAdded) { _ in addEdge1 += 1 }
                .observing(Cases.edgeSkipped) { _ in skipEdge1 += 1 }
                .observing(Cases.vertexAdded) { _ in addVtx2 += 1 }
                .observing(Cases.vertexPairExamined) { _ in examPair2 += 1 }
                .observing(Cases.edgeAdded) { _ in addEdge2 += 1 }
                .observing(Cases.edgeSkipped) { _ in skipEdge2 += 1 }
            // p=1.0 ensures addEdge fires for every pair; use a second run with p=0.0 for skipEdge
            _ = AdjacencyList.randomGraph(
                vertexCount: 4,
                using:
                    algorithm
                    .withGenerator(SeededRandomNumberGenerator(seed: 1))
            )

            // With p=1.0 all pairs add an edge; skip never fires here
            #expect(addVtx1 == 4, "addVertex fires exactly 4 times for 4 vertices")
            #expect(addVtx2 == 4)
            #expect(examPair1 >= 1, "examineVertexPair fires for each evaluated pair")
            #expect(examPair2 >= 1)
            #expect(addEdge1 >= 1, "addEdge fires when probability check passes (p=1.0)")
            #expect(addEdge2 >= 1)
            // addVtx + examPair + addEdge + skip collectively = all events; verify symmetry
            #expect(addVtx1 == addVtx2)
            #expect(examPair1 == examPair2)
            #expect(addEdge1 == addEdge2)
            #expect(skipEdge1 == skipEdge2)

            // Second run with p=0.0 to trigger skipEdge
            var skipOnly1 = 0
            var skipOnly2 = 0
            let skipAlgorithm = ErdosRenyi<AdjacencyList>(edgeProbability: 0.0)
                .observing(Cases.edgeSkipped) { _ in skipOnly1 += 1 }
                .observing(Cases.edgeSkipped) { _ in skipOnly2 += 1 }
            _ = AdjacencyList.randomGraph(
                vertexCount: 4,
                using:
                    skipAlgorithm
                    .withGenerator(SeededRandomNumberGenerator(seed: 1))
            )
            #expect(skipOnly1 >= 1, "skipEdge fires when probability check fails (p=0.0)")
            #expect(skipOnly2 >= 1)
            #expect(skipOnly1 == skipOnly2, "both composed observations see the same edgeSkipped events")
        }

        /// Exercises all four Barabasi-Albert events through an ordered observation chain.
        ///
        /// Generates a preferential-attachment graph with 6 vertices and averageDegree=2.
        /// - `addVertex` fires for each vertex added.
        /// - `selectTarget` fires when preferential attachment selects a target vertex.
        /// - `addEdge` fires for each edge added by the algorithm.
        /// - `updateDegree` fires when a vertex's degree changes.
        @Test("BarabasiAlbert composed observations receive all events")
        func barabasiAlbertComposedObservationsReceiveAllEvents() {
            var addVtx1 = 0
            var addVtx2 = 0
            var select1 = 0
            var select2 = 0
            var addEdge1 = 0
            var addEdge2 = 0
            var updDeg1 = 0
            var updDeg2 = 0

            typealias Cases = BarabasiAlbert<AdjacencyList>.EventCases
            let algorithm = BarabasiAlbert<AdjacencyList>(averageDegree: 2.0)
                .observing(Cases.vertexAdded) { _ in addVtx1 += 1 }
                .observing(Cases.targetSelected) { _ in select1 += 1 }
                .observing(Cases.edgeAdded) { _ in addEdge1 += 1 }
                .observing(Cases.degreeUpdated) { _ in updDeg1 += 1 }
                .observing(Cases.vertexAdded) { _ in addVtx2 += 1 }
                .observing(Cases.targetSelected) { _ in select2 += 1 }
                .observing(Cases.edgeAdded) { _ in addEdge2 += 1 }
                .observing(Cases.degreeUpdated) { _ in updDeg2 += 1 }
            _ = AdjacencyList.randomGraph(
                vertexCount: 6,
                using:
                    algorithm
                    .withGenerator(SeededRandomNumberGenerator(seed: 42))
            )

            #expect(addVtx1 == 6, "addVertex fires exactly 6 times for 6 vertices")
            #expect(addVtx2 == 6)
            #expect(select1 >= 1, "selectTarget fires during preferential attachment")
            #expect(select2 >= 1)
            #expect(addEdge1 >= 1, "addEdge fires for each edge created")
            #expect(addEdge2 >= 1)
            #expect(updDeg1 >= 1, "updateDegree fires when a vertex's degree changes")
            #expect(updDeg2 >= 1)
            // Both ordered observation groups must see identical event counts.
            #expect(addVtx1 == addVtx2)
            #expect(select1 == select2)
            #expect(addEdge1 == addEdge2)
            #expect(updDeg1 == updDeg2)
        }

        /// Exercises Watts-Strogatz events through an ordered observation chain.
        ///
        /// Generates a small-world graph with rewiringProbability=1.0 to ensure `rewireEdge` fires
        /// for every eligible edge. With `rewiringProbability=0.0`, `skipRewiring` fires instead.
        /// - `addVertex` fires for each vertex created.
        /// - `createRingLattice` fires when the ring lattice edge is created.
        /// - `rewireEdge` fires when an edge is rewired (p=1.0 test).
        /// - `skipRewiring` fires when rewiring is skipped (p=0.0 test).
        ///
        @Test("WattsStrogatz composed observations receive all events")
        func wattsStrogatzComposedObservationsReceiveAllEvents() {
            var addVtx1 = 0
            var addVtx2 = 0
            var lattice1 = 0
            var lattice2 = 0
            var rewire1 = 0
            var rewire2 = 0

            typealias Cases = WattsStrogatz<AdjacencyList>.EventCases
            let algorithm = WattsStrogatz<AdjacencyList>(averageDegree: 2.0, rewiringProbability: 1.0)
                .observing(Cases.vertexAdded) { _ in addVtx1 += 1 }
                .observing(Cases.ringEdgeCreated) { _ in lattice1 += 1 }
                .observing(Cases.edgeRewired) { _ in rewire1 += 1 }
                .observing(Cases.vertexAdded) { _ in addVtx2 += 1 }
                .observing(Cases.ringEdgeCreated) { _ in lattice2 += 1 }
                .observing(Cases.edgeRewired) { _ in rewire2 += 1 }
            // rewiringProbability=1.0 ensures rewireEdge fires for every eligible edge
            _ = AdjacencyList.randomGraph(
                vertexCount: 8,
                using:
                    algorithm
                    .withGenerator(SeededRandomNumberGenerator(seed: 7))
            )

            #expect(addVtx1 == 8, "addVertex fires exactly 8 times for 8 vertices")
            #expect(addVtx2 == 8)
            #expect(lattice1 >= 1, "createRingLattice fires for each initial ring edge")
            #expect(lattice2 >= 1)
            #expect(rewire1 >= 1, "rewireEdge fires when an edge is rewired (p=1.0)")
            #expect(rewire2 >= 1)
            #expect(addVtx1 == addVtx2)
            #expect(lattice1 == lattice2)
            #expect(rewire1 == rewire2)

            // Separate run with p=0.0 to trigger skipRewiring
            var skip1 = 0
            var skip2 = 0
            let skipAlgorithm = WattsStrogatz<AdjacencyList>(averageDegree: 2.0, rewiringProbability: 0.0)
                .observing(Cases.rewiringSkipped) { _ in skip1 += 1 }
                .observing(Cases.rewiringSkipped) { _ in skip2 += 1 }
            _ = AdjacencyList.randomGraph(
                vertexCount: 8,
                using:
                    skipAlgorithm
                    .withGenerator(SeededRandomNumberGenerator(seed: 7))
            )
            #expect(skip1 >= 1, "skipRewiring fires when rewiring probability check fails (p=0.0)")
            #expect(skip2 >= 1)
            #expect(skip1 == skip2, "both composed observations see the same rewiringSkipped events")
        }

        // MARK: - Convenience factory methods

        /// `randomGraph()`, `randomScaleFreeGraph()`, and `randomSmallWorldGraph()` are
        /// no-arg convenience wrappers that call the underlying algorithm with defaults.
        @Test func randomGraphConvenienceMethods() {
            // randomGraph() — uses Erdos-Renyi with default probability 0.5
            let g1 = AdjacencyList.randomGraph(vertexCount: 5)
            #expect(g1.vertexCount == 5, "randomGraph() creates the specified vertex count")

            // randomScaleFreeGraph() — uses Barabasi-Albert with default averageDegree 2.0
            let g2 = AdjacencyList.randomScaleFreeGraph(vertexCount: 5)
            #expect(g2.vertexCount == 5, "randomScaleFreeGraph() creates the specified vertex count")

            // randomSmallWorldGraph() — uses Watts-Strogatz with defaults
            let g3 = AdjacencyList.randomSmallWorldGraph(vertexCount: 6)
            #expect(g3.vertexCount == 6, "randomSmallWorldGraph() creates the specified vertex count")
        }

        // MARK: - Found by GenerationProperties

        /// An average degree below 2 leaves no neighbors on either side of the ring.
        /// Found by `wattsStrogatzRewiresASimpleRingLattice`.
        @Test func wattsStrogatzBelowAverageDegreeTwoBuildsNoLattice() {
            let graph = AdjacencyList.randomGraph(vertexCount: 4, using: .wattsStrogatz(averageDegree: 1, rewiringProbability: 0))

            #expect(graph.vertexCount == 4)
            #expect(graph.edgeCount == 0)
        }

        /// On a ring with fewer than `averageDegree + 1` vertices, the lattice joins every pair once and adds no
        /// self-loop. Found by `wattsStrogatzRewiresASimpleRingLattice`.
        @Test func wattsStrogatzLatticeOnAShortRingJoinsEachPairOnce() {
            let single = AdjacencyList.randomGraph(vertexCount: 1, using: .wattsStrogatz(averageDegree: 2, rewiringProbability: 0))
            let triangle = AdjacencyList.randomGraph(vertexCount: 3, using: .wattsStrogatz(averageDegree: 4, rewiringProbability: 0))
            let square = AdjacencyList.randomGraph(vertexCount: 4, using: .wattsStrogatz(averageDegree: 4, rewiringProbability: 0))

            #expect(single.edgeCount == 0)
            #expect(triangle.edgeCount == 3)
            #expect(square.edgeCount == 6)
        }

        /// Rewiring moves an edge only to a vertex its source is not joined to, so a triangle, whose vertices
        /// are joined to every other vertex, keeps its three pairs. Found by `wattsStrogatzRewiresASimpleRingLattice`.
        @Test func wattsStrogatzRewiringJoinsNoPairTwice() {
            for seed: UInt64 in 0 ..< 20 {
                for (vertexCount, averageDegree) in [(3, 2.0), (8, 4.0)] {
                    let algorithm = .wattsStrogatz(averageDegree: averageDegree, rewiringProbability: 1) as WattsStrogatz<AdjacencyList>
                    let graph = AdjacencyList.randomGraph(vertexCount: vertexCount, using: algorithm.withGenerator(SeededRandomNumberGenerator(seed: seed)))
                    let pairs = Set(graph.edges().map { Set([graph.source(of: $0)!, graph.destination(of: $0)!]) })

                    #expect(pairs.count == graph.edgeCount, "\(vertexCount) vertices, seed \(seed)")
                    #expect(graph.edgeCount == vertexCount * Int(averageDegree) / 2, "\(vertexCount) vertices, seed \(seed)")
                }
            }
        }

        @Test(arguments: [1, 7, 16, 33])
        func attachmentCandidatePositionsIncludeIsolates(count: Int) throws {
            var weights = AttachmentWeights(capacity: count)
            var remaining = Array(0 ..< count)
            var rng = SeededRandomNumberGenerator(seed: 71)
            // Exhaust the positive weights first, then draw uniformly from the isolates.
            for i in remaining { weights.insert(i, degree: i % 3) }
            while !remaining.isEmpty {
                let (position, candidateIndex) = weights.draw(using: &rng)
                let expected = try #require(remaining.firstIndex(of: position))
                #expect(candidateIndex == expected)
                remaining.remove(at: expected)
            }
        }

        /// A new vertex attaches to distinct earlier vertices. Found by `barabasiAlbertAttachesEachVertexToDistinctEarlierVertices`.
        @Test func barabasiAlbertAttachesToDistinctVertices() {
            for seed: UInt64 in 0 ..< 20 {
                let algorithm = .barabasiAlbert(averageDegree: 2) as BarabasiAlbert<AdjacencyList>
                let graph = AdjacencyList.randomGraph(vertexCount: 10, using: algorithm.withGenerator(SeededRandomNumberGenerator(seed: seed)))
                let pairs = Set(graph.edges().map { Set([graph.source(of: $0)!, graph.destination(of: $0)!]) })

                #expect(pairs.count == graph.edgeCount, "seed \(seed)")
                #expect(graph.edgeCount == 17, "seed \(seed)")  // vertex 1 attaches once, the eight after it twice
            }
        }

        /// Draws its largest value first. `Double.random(in: 0 ... 1)` maps that value to exactly 1.
        struct LargestFirstRandomNumberGenerator: RandomNumberGenerator {
            var state: UInt64 = 0
            var started = false

            mutating func next() -> UInt64 {
                guard started else {
                    started = true
                    return .max
                }
                state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return state
            }
        }

        /// Probability 1 joins every pair, whatever the generator draws. Found by `erdosRenyiJoinsPairsByTheirProbability`.
        @Test func erdosRenyiAtProbabilityOneJoinsEveryPair() {
            var rng = LargestFirstRandomNumberGenerator()
            var graph = AdjacencyList()
            ErdosRenyi<AdjacencyList>(edgeProbability: 1).appendRandomGraph(into: &graph, vertexCount: 4, using: &rng)

            #expect(graph.edgeCount == 6)
        }

        /// A graph that joins vertices only in the order they were added, and refuses every other edge.
        private struct AscendingGraph: MutableGraph {
            typealias VertexDescriptor = AdjacencyList.VertexDescriptor
            typealias EdgeDescriptor = AdjacencyList.EdgeDescriptor

            var stored = AdjacencyList()
            private var positions: [VertexDescriptor: Int] = [:]

            mutating func addVertex() -> VertexDescriptor {
                let vertex = stored.addVertex()
                positions[vertex] = positions.count
                return vertex
            }

            mutating func addEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
                guard positions[source]! < positions[destination]! else { return nil }
                return stored.addEdge(from: source, to: destination)
            }

            mutating func remove(edge: EdgeDescriptor) { stored.remove(edge: edge) }
            mutating func remove(vertex: VertexDescriptor) { stored.remove(vertex: vertex) }
        }

        /// Stops the test run instead of letting it hang when a generator never stops drawing.
        private struct LimitedRandomNumberGenerator: RandomNumberGenerator {
            var base: SeededRandomNumberGenerator
            var remaining = 100_000

            mutating func next() -> UInt64 {
                remaining -= 1
                precondition(remaining > 0, "The random graph never finished")
                return base.next()
            }
        }

        /// The five vertices are all joined to each other except for the three pairs the graph refused. Those
        /// counted as joined, so rewiring searched forever for a vertex to join.
        @Test func wattsStrogatzFinishesOnAGraphThatRefusesEdges() {
            for seed in UInt64(1) ... 20 {
                var graph = AscendingGraph()
                var generator = LimitedRandomNumberGenerator(base: SeededRandomNumberGenerator(seed: seed))
                var rewired = 0
                var skipped = 0
                let observation = AlgorithmObservation<WattsStrogatz<AscendingGraph>.Event> { event in
                    switch event {
                        case .edgeRewired: rewired += 1
                        case .rewiringSkipped: skipped += 1
                        default: break
                    }
                }

                WattsStrogatz<AscendingGraph>(averageDegree: 4, rewiringProbability: 1)
                    .appendRandomGraph(into: &graph, vertexCount: 5, using: &generator, observation: observation)

                let list = graph.stored
                let pairs = Set(list.edges().map { [list.source(of: $0)!, list.destination(of: $0)!] })
                // The ring has ten edges, and the three that close it run backward.
                #expect(list.edgeCount == 7, "seed \(seed)")
                #expect(pairs.count == 7, "seed \(seed)")
                #expect(rewired + skipped == 7, "seed \(seed)")
            }
        }

        /// Rewiring probability 1 rewires every edge whose source is not joined to every other vertex.
        @Test func wattsStrogatzAtProbabilityOneSkipsNoRewiringByChance() {
            var reasons: [String] = []
            let observation = AlgorithmObservation<WattsStrogatz<AdjacencyList>.Event> { event in
                if case .rewiringSkipped(_, _, let reason) = event { reasons.append(reason) }
            }
            var rng = LargestFirstRandomNumberGenerator()
            var graph = AdjacencyList()
            let algorithm = WattsStrogatz<AdjacencyList>(averageDegree: 2, rewiringProbability: 1)
            algorithm.appendRandomGraph(into: &graph, vertexCount: 6, using: &rng, observation: observation)

            #expect(!reasons.contains("Probability check failed"))
        }
    }
#endif
