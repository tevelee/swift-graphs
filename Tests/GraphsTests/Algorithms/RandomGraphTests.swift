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

        private func checkReplay(_ algorithm: some RandomGraphAlgorithm<AdjacencyList>, count: Int, seed: UInt64) {
            func generate() -> AdjacencyList {
                AdjacencyList.randomGraph(vertexCount: count, using: algorithm.withGenerator(SeededRandomNumberGenerator(seed: seed)))
            }

            // Compare endpoints by insertion position, independent of descriptor identity.
            func rows(_ graph: AdjacencyList) -> [[Int?]] {
                let index = graph.vertexIndex()
                return index.descriptors.map { vertex in
                    graph.successors(of: vertex).map { index[$0] }
                }
            }

            let first = generate()
            let replay = generate()
            #expect(first.vertexCount == count && replay.vertexCount == count)
            #expect(first.edgeCount == replay.edgeCount)
            #expect(rows(first) == rows(replay))
        }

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
            checkReplay(algorithm, count: 5, seed: 123)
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
                using: .barabasiAlbert(edgesPerVertex: 4).withGenerator(SeededRandomNumberGenerator(seed: 789))
            )

            #expect(graph.vertexCount == 20)
            #expect(graph.edgeCount > 0)
        }

        @Test(arguments: [1, 2, 3, 8])
        func barabasiAlbertCapsDegreeAtAvailableNeighbors(_ count: Int) {
            let graph = AdjacencyList.randomGraph(
                vertexCount: count,
                using: .barabasiAlbert(edgesPerVertex: .max)
                    .withGenerator(SeededRandomNumberGenerator(seed: 789))
            )
            #expect(graph.edgeCount == count * (count - 1) / 2)
        }

        @Test("Barabasi-Albert reproducibility with seeded generator")
        func barabasiAlbertReproducibility() {
            let algorithm = .barabasiAlbert(edgesPerVertex: 3) as BarabasiAlbert<AdjacencyList>
            checkReplay(algorithm, count: 10, seed: 999)
        }

        @Test("Barabasi-Albert scale-free property")
        func barabasiAlbertScaleFreeProperty() {
            let graph = AdjacencyList.randomGraph(
                vertexCount: 50,
                using: .barabasiAlbert(edgesPerVertex: 4)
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
                using: .barabasiAlbert(edgesPerVertex: 3)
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
            checkReplay(algorithm, count: 12, seed: 444)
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

            #expect(regularGraph.vertexCount == randomGraph.vertexCount)
            #expect(regularGraph.edgeCount == 32 && randomGraph.edgeCount == 32)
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

        @Test(arguments: [(0, 0.5, 777, 0), (1, 0.5, 888, 0), (5, 0.0, 999, 0), (4, 1.0, 1000, 6)])
        func erdosRenyiBoundaries(count: Int, probability: Double, seed: Int, edges: Int) {
            let graph = AdjacencyList.randomGraph(
                vertexCount: count,
                using: .erdosRenyi(edgeProbability: probability).withGenerator(SeededRandomNumberGenerator(seed: UInt64(seed)))
            )
            #expect(graph.vertexCount == count)
            #expect(graph.edgeCount == edges)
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
                using: .barabasiAlbert(edgesPerVertex: 3)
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

        private enum Step {
            case vertex, pair, added, skipped, selected, updated, ring, rewired
        }

        @Test(arguments: [0.0, 1.0])
        func erdosRenyiComposedObservationsReceiveAllEvents(probability: Double) {
            var first: [Step] = []
            var second: [Step] = []
            typealias Cases = ErdosRenyi<AdjacencyList>.EventCases
            let algorithm = ErdosRenyi<AdjacencyList>(edgeProbability: probability)
                .observing(Cases.vertexAdded) { _ in first.append(.vertex) }
                .observing(Cases.vertexPairExamined) { _ in first.append(.pair) }
                .observing(Cases.edgeAdded) { _ in first.append(.added) }
                .observing(Cases.edgeSkipped) { _ in first.append(.skipped) }
                .observing(Cases.vertexAdded) { _ in second.append(.vertex) }
                .observing(Cases.vertexPairExamined) { _ in second.append(.pair) }
                .observing(Cases.edgeAdded) { _ in second.append(.added) }
                .observing(Cases.edgeSkipped) { _ in second.append(.skipped) }
            _ = AdjacencyList.randomGraph(vertexCount: 4, using: algorithm.withGenerator(SeededRandomNumberGenerator(seed: 1)))

            var expected = Array(repeating: Step.vertex, count: 4)
            for _ in 0 ..< 6 { expected += [.pair, probability == 1 ? .added : .skipped] }
            #expect(first == expected)
            #expect(second == expected)
        }

        @Test func barabasiAlbertComposedObservationsReceiveAllEvents() {
            var first: [Step] = []
            var second: [Step] = []
            typealias Cases = BarabasiAlbert<AdjacencyList>.EventCases
            let algorithm = BarabasiAlbert<AdjacencyList>(edgesPerVertex: 2)
                .observing(Cases.vertexAdded) { _ in first.append(.vertex) }
                .observing(Cases.targetSelected) { _ in first.append(.selected) }
                .observing(Cases.edgeAdded) { _ in first.append(.added) }
                .observing(Cases.degreeUpdated) { _ in first.append(.updated) }
                .observing(Cases.vertexAdded) { _ in second.append(.vertex) }
                .observing(Cases.targetSelected) { _ in second.append(.selected) }
                .observing(Cases.edgeAdded) { _ in second.append(.added) }
                .observing(Cases.degreeUpdated) { _ in second.append(.updated) }
            _ = AdjacencyList.randomGraph(vertexCount: 6, using: algorithm.withGenerator(SeededRandomNumberGenerator(seed: 42)))

            var expected: [Step] = []
            for earlier in 0 ..< 6 {
                expected.append(.vertex)
                for _ in 0 ..< min(earlier, 2) { expected += [.selected, .added, .updated] }
            }
            #expect(first == expected)
            #expect(second == expected)
        }

        @Test(arguments: [0.0, 1.0])
        func wattsStrogatzComposedObservationsReceiveAllEvents(probability: Double) {
            var first: [Step] = []
            var second: [Step] = []
            typealias Cases = WattsStrogatz<AdjacencyList>.EventCases
            let algorithm = WattsStrogatz<AdjacencyList>(averageDegree: 2, rewiringProbability: probability)
                .observing(Cases.vertexAdded) { _ in first.append(.vertex) }
                .observing(Cases.ringEdgeCreated) { _ in first.append(.ring) }
                .observing(Cases.edgeRewired) { _ in first.append(.rewired) }
                .observing(Cases.rewiringSkipped) { _ in first.append(.skipped) }
                .observing(Cases.vertexAdded) { _ in second.append(.vertex) }
                .observing(Cases.ringEdgeCreated) { _ in second.append(.ring) }
                .observing(Cases.edgeRewired) { _ in second.append(.rewired) }
                .observing(Cases.rewiringSkipped) { _ in second.append(.skipped) }
            _ = AdjacencyList.randomGraph(vertexCount: 8, using: algorithm.withGenerator(SeededRandomNumberGenerator(seed: 7)))

            var expected = Array(repeating: Step.vertex, count: 8)
            expected += Array(repeating: .ring, count: 8)
            expected += Array(repeating: probability == 1 ? .rewired : .skipped, count: 8)
            #expect(first == expected)
            #expect(second == expected)
        }

        // MARK: - Convenience factory methods

        /// `randomGraph()`, `randomScaleFreeGraph()`, and `randomSmallWorldGraph()` are
        /// no-arg convenience wrappers that call the underlying algorithm with defaults.
        @Test func randomGraphConvenienceMethods() {
            // randomGraph() — uses Erdos-Renyi with default probability 0.5
            let g1 = AdjacencyList.randomGraph(vertexCount: 5)
            #expect(g1.vertexCount == 5, "randomGraph() creates the specified vertex count")

            // randomScaleFreeGraph() — uses Barabasi-Albert with two edges per vertex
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
                let (position, candidateIndex, degree) = weights.draw(using: &rng)
                let expected = try #require(remaining.firstIndex(of: position))
                #expect(candidateIndex == expected)
                #expect(degree == position % 3)
                remaining.remove(at: expected)
            }
        }

        /// A new vertex attaches to distinct earlier vertices. Found by `barabasiAlbertAttachesEachVertexToDistinctEarlierVertices`.
        @Test func barabasiAlbertAttachesToDistinctVertices() {
            for seed: UInt64 in 0 ..< 20 {
                let algorithm = .barabasiAlbert(edgesPerVertex: 2) as BarabasiAlbert<AdjacencyList>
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

        /// Counts the numbers it hands out.
        private struct CountingRandomNumberGenerator: RandomNumberGenerator {
            var base: SeededRandomNumberGenerator
            var draws = 0

            mutating func next() -> UInt64 {
                draws += 1
                return base.next()
            }
        }

        /// A gap of `n` pairs needs `n` misses in a row and then a hit. The draws include the smallest and the largest one.
        @Test(arguments: [0.001, 0.04, 0.3, 0.5, 0.75, 0.999])
        func edgeGapsFollowTheChanceOfMissesInARow(probability: Double) {
            struct Constant: RandomNumberGenerator {
                var value: UInt64
                func next() -> UInt64 { value }
            }
            let pairs: UInt64 = 5000
            let gaps = EdgeGaps(edgeProbability: probability, pairCount: pairs)
            // Double.random keeps the lower 53 bits.
            let values: [UInt64] = [1, (1 << 53) - 1] + (1 ..< 256).map { $0 << 45 }
            for value in values {
                var generator = Constant(value: value)
                let draw = Double.random(in: 0 ..< 1, using: &generator)
                var misses: UInt64 = 0
                var chance = 1 - probability
                while draw < chance, misses < pairs {
                    misses += 1
                    chance *= 1 - probability
                }
                let gap = gaps.next(using: &generator)
                #expect(misses == pairs ? gap >= pairs : gap == misses, "draw \(draw)")
            }
        }

        @Test func aLongGapRetainsTheProbabilityOfASinglePair() {
            struct Half: RandomNumberGenerator {
                func next() -> UInt64 { 1 << 63 }
            }

            // floor(log(0.5) / log1p(-1e-10)), calculated with 60 decimal digits.
            var half = Half()
            let gaps = EdgeGaps(edgeProbability: 1e-10, pairCount: 10_000_000_000)
            #expect(gaps.next(using: &half) == 6_931_471_805)
        }

        @Test func tinyProbabilitiesCanReachEveryPair() {
            struct FirstDraw: RandomNumberGenerator {
                var value: UInt64
                mutating func next() -> UInt64 {
                    defer { value = .max }
                    return value
                }
            }

            // 1 - p rounds to 1. Each pair still spans nearly 512 of the 2^64 possible draws.
            let probability = 0x1p-55
            let pairs = [[0, 1], [0, 2], [0, 3], [1, 2], [1, 3], [2, 3]]
            for (position, pair) in pairs.enumerated() {
                var generator = FirstDraw(value: UInt64(position * 512 + 256))
                var graph = AdjacencyList()
                ErdosRenyi<AdjacencyList>(edgeProbability: probability).appendRandomGraph(into: &graph, vertexCount: 4, using: &generator)
                let index = graph.vertexIndex()
                let edges = graph.edges().map { [index[graph.source(of: $0)!]!, index[graph.destination(of: $0)!]!] }
                #expect(edges == [pair])
            }
        }

        @Test func erdosRenyiJoinsEachPairWithTheSameChance() {
            var generator = SeededRandomNumberGenerator(seed: 11)
            var counts = Array(repeating: 0, count: 25)
            for _ in 0 ..< 4000 {
                var graph = AdjacencyList()
                ErdosRenyi<AdjacencyList>(edgeProbability: 0.25).appendRandomGraph(into: &graph, vertexCount: 5, using: &generator)
                let index = graph.vertexIndex()
                for edge in graph.edges() { counts[index[graph.source(of: edge)!]! * 5 + index[graph.destination(of: edge)!]!] += 1 }
            }
            for source in 0 ..< 5 {
                for destination in 0 ..< 5 {
                    // Five standard deviations on each side of 1000.
                    let expected = source < destination ? 860 ... 1140 : 0 ... 0
                    #expect(expected.contains(counts[source * 5 + destination]), "\(source) to \(destination)")
                }
            }
        }

        @Test func anEmptyGraphNeedsNoDrawAndLongGapsFit() {
            var generator = CountingRandomNumberGenerator(base: SeededRandomNumberGenerator(seed: 3))
            var graph = AdjacencyList()
            ErdosRenyi<AdjacencyList>(edgeProbability: 0.5).appendRandomGraph(into: &graph, vertexCount: 1, using: &generator)
            #expect(generator.draws == 0)
            let gaps = EdgeGaps(edgeProbability: 0, pairCount: .max)
            let gap = gaps.next(using: &generator)
            #expect(gap == UInt64.max)
        }

        @Test func sparseErdosRenyiDrawsOneNumberPerEdge() {
            var generator = CountingRandomNumberGenerator(base: SeededRandomNumberGenerator(seed: 3))
            var graph = AdjacencyList()
            ErdosRenyi<AdjacencyList>(edgeProbability: 0.01).appendRandomGraph(into: &graph, vertexCount: 300, using: &generator)
            #expect(graph.edgeCount > 300)
            #expect(generator.draws <= graph.edgeCount + 1)
        }

        @Test(arguments: [0.02, 0.5, 0.98])
        func observingErdosRenyiReportsEachPairOfTheSameGraph(probability: Double) {
            let algorithm = ErdosRenyi<AdjacencyList>(edgeProbability: probability)
            var plainGenerator = SeededRandomNumberGenerator(seed: 5)
            var plain = AdjacencyList()
            algorithm.appendRandomGraph(into: &plain, vertexCount: 20, using: &plainGenerator)

            var examined: [[AdjacencyList.VertexDescriptor]] = []
            var decided: [[AdjacencyList.VertexDescriptor]] = []
            var added: [[AdjacencyList.VertexDescriptor]] = []
            let observation = AlgorithmObservation<ErdosRenyi<AdjacencyList>.Event> { event in
                switch event {
                    case .vertexPairExamined(let first, let second):
                        #expect(examined.count == decided.count)
                        examined.append([first, second])
                    case .edgeAdded(let source, let destination):
                        decided.append([source, destination])
                        added.append([source, destination])
                    case .edgeSkipped(let source, let destination, _): decided.append([source, destination])
                    default: break
                }
            }
            var observedGenerator = SeededRandomNumberGenerator(seed: 5)
            var observed = AdjacencyList()
            algorithm.appendRandomGraph(into: &observed, vertexCount: 20, using: &observedGenerator, observation: observation)

            let vertices = Array(observed.vertices())
            let pairs = vertices.indices.flatMap { i in vertices[(i + 1)...].map { [vertices[i], $0] } }
            #expect(examined == pairs)
            #expect(decided == pairs)
            func positions(_ graph: AdjacencyList) -> [[Int?]] {
                let index = graph.vertexIndex()
                return graph.vertices().map { graph.successors(of: $0).map { index[$0] } }
            }
            #expect(positions(plain) == positions(observed))
            #expect(added.count == plain.edgeCount)
        }

        /// A graph that accepts only one direction of each pair, based on insertion positions.
        private struct OrderedGraph: MutableGraph {
            typealias VertexDescriptor = AdjacencyList.VertexDescriptor
            typealias EdgeDescriptor = AdjacencyList.EdgeDescriptor

            var stored = AdjacencyList()
            var accepts: (Int, Int) -> Bool = (<)
            private var positions: [VertexDescriptor: Int] = [:]

            mutating func addVertex() -> VertexDescriptor {
                let vertex = stored.addVertex()
                positions[vertex] = positions.count
                return vertex
            }

            mutating func addEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
                guard accepts(positions[source]!, positions[destination]!) else { return nil }
                return stored.addEdge(from: source, to: destination)
            }

            mutating func remove(edge: EdgeDescriptor) { stored.remove(edge: edge) }
            mutating func remove(vertex: VertexDescriptor) { stored.remove(vertex: vertex) }
        }

        @Test func refusedRingEdgesLeaveTheReverseDirectionAvailable() {
            var graph = OrderedGraph()
            graph.accepts = (>)
            var rng = SeededRandomNumberGenerator(seed: 7)
            // A complete ring offers each pair in ascending order first.
            WattsStrogatz<OrderedGraph>(averageDegree: 6, rewiringProbability: 0)
                .appendRandomGraph(into: &graph, vertexCount: 4, using: &rng)
            let list = graph.stored
            #expect(list.vertices().map { list.outDegree(of: $0) } == [0, 1, 2, 3])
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
                var graph = OrderedGraph()
                var generator = LimitedRandomNumberGenerator(base: SeededRandomNumberGenerator(seed: seed))
                var rewired = 0
                var skipped = 0
                let observation = AlgorithmObservation<WattsStrogatz<OrderedGraph>.Event> { event in
                    switch event {
                        case .edgeRewired: rewired += 1
                        case .rewiringSkipped: skipped += 1
                        default: break
                    }
                }

                WattsStrogatz<OrderedGraph>(averageDegree: 4, rewiringProbability: 1)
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
