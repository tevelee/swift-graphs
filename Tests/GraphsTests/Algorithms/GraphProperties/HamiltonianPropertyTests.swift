#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Testing

    @testable import Graphs

    private typealias TestGraph = AdjacencyList

    struct HamiltonianPropertyTests {

        // MARK: - Core Behavior (Dirac Theorem)

        @Test func diracEmptyGraph() {
            let graph = AdjacencyList()
            #expect(!graph.hamiltonian.satisfiesDirac(using: DiracProperty<AdjacencyList>()))
        }

        @Test func diracSingleVertex() {
            var graph = AdjacencyList()
            graph.addVertex { $0.label = "A" }
            #expect(!graph.hamiltonian.satisfiesDirac(using: DiracProperty<AdjacencyList>()))
        }

        @Test func diracTwoVertices() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            graph.addEdge(from: a, to: b)
            #expect(!graph.hamiltonian.satisfiesDirac(using: DiracProperty<AdjacencyList>()))
        }

        @Test func diracCompleteGraph() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // Complete graph K4, each edge stored in both directions - each vertex has 3 neighbors, min required is 4/2 = 2
            for (u, v) in [(a, b), (a, c), (a, d), (b, c), (b, d), (c, d)] {
                graph.addEdge(from: u, to: v)
                graph.addEdge(from: v, to: u)
            }

            #expect(graph.hamiltonian.satisfiesDirac(using: DiracProperty<AdjacencyList>()))
        }

        @Test func diracSatisfiesCondition() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            let e = graph.addVertex { $0.label = "E" }

            // Each edge stored in both directions - every vertex has at least 3 neighbors, min required is 5/2 = 2.5
            for (u, v) in [(a, b), (a, c), (a, d), (b, c), (b, d), (c, d), (d, e), (e, a), (e, b)] {
                graph.addEdge(from: u, to: v)
                graph.addEdge(from: v, to: u)
            }

            #expect(graph.hamiltonian.satisfiesDirac(using: DiracProperty<AdjacencyList>()))
        }

        @Test func diracDoesNotSatisfyCondition() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // Linear graph: A-B-C-D, each vertex has degree 1 or 2, min required is 4/2 = 2
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: d)

            #expect(!graph.hamiltonian.satisfiesDirac(using: DiracProperty<AdjacencyList>()))
        }

        // MARK: - Core Behavior (Ore Theorem)

        @Test func oreEmptyGraph() {
            let graph = AdjacencyList()
            #expect(!graph.hamiltonian.satisfiesOre(using: OreProperty<AdjacencyList>()))
        }

        @Test func oreSingleVertex() {
            var graph = AdjacencyList()
            graph.addVertex { $0.label = "A" }
            #expect(!graph.hamiltonian.satisfiesOre(using: OreProperty<AdjacencyList>()))
        }

        @Test func oreTwoVertices() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            graph.addEdge(from: a, to: b)
            #expect(!graph.hamiltonian.satisfiesOre(using: OreProperty<AdjacencyList>()))
        }

        @Test func oreCompleteGraph() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // Complete graph K4, each edge stored in both directions - all vertices are adjacent, so Ore's condition is trivially satisfied
            for (u, v) in [(a, b), (a, c), (a, d), (b, c), (b, d), (c, d)] {
                graph.addEdge(from: u, to: v)
                graph.addEdge(from: v, to: u)
            }

            #expect(graph.hamiltonian.satisfiesOre(using: OreProperty<AdjacencyList>()))
        }

        @Test func oreSatisfiesCondition() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // Each edge stored in both directions: A(3) - B(2) - C(3) - D(2), plus A - C
            // B and D are the only non-adjacent pair, with 2 + 2 = 4 >= 4 neighbors ✓
            for (u, v) in [(a, b), (a, d), (a, c), (b, c), (c, d)] {
                graph.addEdge(from: u, to: v)
                graph.addEdge(from: v, to: u)
            }

            #expect(graph.hamiltonian.satisfiesOre(using: OreProperty<AdjacencyList>()))
        }

        @Test func oreDoesNotSatisfyCondition() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // Linear graph: A-B-C-D
            // A and C are non-adjacent, degree sum = 1 + 1 = 2 < 4 ✗
            // A and D are non-adjacent, degree sum = 1 + 1 = 2 < 4 ✗
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: d)

            #expect(!graph.hamiltonian.satisfiesOre(using: OreProperty<AdjacencyList>()))
        }

        @Test func oreWithIsolatedVertices() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            _ = graph.addVertex { $0.label = "C" }
            _ = graph.addVertex { $0.label = "D" }

            // A and B connected, C and D isolated
            // A-C: degree sum = 1 + 0 = 1 < 4 ✗
            graph.addEdge(from: a, to: b)

            #expect(!graph.hamiltonian.satisfiesOre(using: OreProperty<AdjacencyList>()))
        }

        // MARK: - Distinct Neighbors and Arc Direction

        /// The path 1–0–2 stored in both directions. Vertex 1 has one neighbor, fewer than 3/2.
        @Test func diracCountsEachNeighborOnce() {
            let path = undirectedGraph(vertexCount: 3, edges: [(1, 0), (0, 2)])
            #expect(!path.hamiltonian.satisfiesDirac(using: DiracProperty<AdjacencyList>()))
        }

        /// The disjoint edges 0–3 and 1–2 stored in both directions. Non-adjacent vertices have 1 + 1 < 4 neighbors.
        @Test func oreCountsEachNeighborOnce() {
            let edges = undirectedGraph(vertexCount: 4, edges: [(0, 3), (1, 2)])
            #expect(!edges.hamiltonian.satisfiesOre(using: OreProperty<AdjacencyList>()))
        }

        /// The path 0–1–2 with every edge stored twice in each direction and a loop at every vertex.
        @Test func degreeChecksIgnoreLoopsAndParallelArcs() {
            var graph = undirectedGraph(vertexCount: 3, edges: [(0, 1), (1, 2), (0, 1), (1, 2)])
            for vertex in Array(graph.vertices()) {
                graph.addEdge(from: vertex, to: vertex)
            }
            #expect(!graph.hamiltonian.satisfiesDirac(using: DiracProperty<AdjacencyList>()))
            #expect(!graph.hamiltonian.satisfiesOre(using: OreProperty<AdjacencyList>()))
        }

        /// One arc per pair of K4, always from the earlier vertex to the later one: an acyclic tournament.
        @Test func degreeChecksFollowArcDirection() {
            let tournament = transitiveTournament()
            #expect(!tournament.hamiltonian.satisfiesDirac(using: DiracProperty<AdjacencyList>()))
            #expect(!tournament.hamiltonian.satisfiesOre(using: OreProperty<AdjacencyList>()))
        }

        // MARK: - Core Behavior (Hybrid)

        @Test func hybridHamiltonianCycle() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // Complete graph K4, each edge stored in both directions - satisfies Dirac's theorem
            for (u, v) in [(a, b), (a, c), (a, d), (b, c), (b, d), (c, d)] {
                graph.addEdge(from: u, to: v)
                graph.addEdge(from: v, to: u)
            }

            #expect(graph.hamiltonian.hasCycle())
        }

        @Test func hybridHamiltonianPath() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // Complete graph K4, each edge stored in both directions - satisfies Dirac's theorem, so has both cycle and path
            for (u, v) in [(a, b), (a, c), (a, d), (b, c), (b, d), (c, d)] {
                graph.addEdge(from: u, to: v)
                graph.addEdge(from: v, to: u)
            }

            #expect(graph.hamiltonian.hasPath())
        }

        @Test func hybridFallbackToAlgorithm() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            // Linear graph: A-B-C - doesn't satisfy theorems but has Hamiltonian path
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: c)

            // Debug: Check what the individual algorithms return
            let dirac = DiracProperty<TestGraph>()
            let ore = OreProperty<TestGraph>()

            let satisfiesDirac = graph.hamiltonian.satisfiesDirac(using: dirac)
            let satisfiesOre = graph.hamiltonian.satisfiesOre(using: ore)

            // This should be false for a linear graph
            #expect(!satisfiesDirac, "Linear graph should not satisfy Dirac's theorem")
            #expect(!satisfiesOre, "Linear graph should not satisfy Ore's theorem")

            #expect(graph.hamiltonian.hasPath())
            // Linear graph A-B-C doesn't have a Hamiltonian cycle (needs to return to start)
            #expect(!graph.hamiltonian.hasCycle())
        }

        @Test func hybridFindsNoCycleWhereNeighborsAreCountedOnce() {
            #expect(!undirectedGraph(vertexCount: 3, edges: [(1, 0), (0, 2)]).hamiltonian.hasCycle())
            #expect(!undirectedGraph(vertexCount: 4, edges: [(0, 3), (1, 2)]).hamiltonian.hasPath())
            #expect(!undirectedGraph(vertexCount: 4, edges: [(1, 0), (2, 0), (2, 1)]).hamiltonian.hasPath())
        }

        @Test func hybridFollowsArcDirection() {
            let tournament = transitiveTournament()
            #expect(!tournament.hamiltonian.hasCycle())
            #expect(tournament.hamiltonian.hasPath())
        }

        @Test func hybridNoHamiltonianPath() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            _ = graph.addVertex { $0.label = "C" }
            _ = graph.addVertex { $0.label = "D" }

            // Disconnected graph - no Hamiltonian path
            graph.addEdge(from: a, to: b)
            // c and d are isolated

            #expect(!graph.hamiltonian.hasPath())
            #expect(!graph.hamiltonian.hasCycle())
        }

        // MARK: - Observation Support

        @Test func diracObservation() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            graph.addEdge(from: a, to: b)

            var observationCalls: [String] = []
            typealias Cases = DiracProperty<TestGraph>.EventCases
            let observed = DiracProperty<TestGraph>()
                .observing(Cases.insufficientVertexCount) { count in
                    observationCalls.append("insufficientVertexCount(\(count))")
                }
                .observing(Cases.minimumDegreeComputed) { degree in
                    observationCalls.append("minimumDegreeComputed(\(degree))")
                }
                .observing(Cases.vertexDegreeChecked) { value in
                    observationCalls.append("vertexDegreeChecked(\(value.vertex), \(value.degree), \(value.minimum))")
                }
                .observing(Cases.vertexDegreeTooLow) { value in
                    observationCalls.append("vertexDegreeTooLow(\(value.vertex), \(value.degree), \(value.minimum))")
                }

            _ = graph.hamiltonian.satisfiesDirac(using: observed)

            #expect(observationCalls.contains("insufficientVertexCount(2)"))
        }

        @Test func oreObservation() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            graph.addEdge(from: a, to: b)

            var observationCalls: [String] = []
            typealias Cases = OreProperty<TestGraph>.EventCases
            let observed = OreProperty<TestGraph>()
                .observing(Cases.insufficientVertexCount) { count in
                    observationCalls.append("insufficientVertexCount(\(count))")
                }
                .observing(Cases.vertexCountChecked) { count in
                    observationCalls.append("vertexCountChecked(\(count))")
                }
                .observing(Cases.vertexPairChecked) { value in
                    observationCalls.append("vertexPairChecked(\(value.0), \(value.1), \(value.adjacent))")
                }
                .observing(Cases.degreeSumChecked) { value in
                    observationCalls.append("degreeSumChecked(\(value.0), \(value.1), \(value.sum), \(value.required))")
                }
                .observing(Cases.degreeSumTooLow) { value in
                    observationCalls.append("degreeSumTooLow(\(value.0), \(value.1), \(value.sum), \(value.required))")
                }

            _ = graph.hamiltonian.satisfiesOre(using: observed)

            #expect(observationCalls.contains("insufficientVertexCount(2)"))
        }

        // MARK: - Composition

        /// Repeated observations compose synchronously and each receive the selected events.
        @Test func diracComposedObservations() {
            // Build a graph with 4 vertices where Dirac's condition is checked per-vertex
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            let d = graph.addVertex()
            // K4: all pairs connected → each vertex has degree 3 ≥ n/2 = 2 → Dirac satisfied
            for (u, v) in [(a, b), (a, c), (a, d), (b, c), (b, d), (c, d)] {
                graph.addEdge(from: u, to: v)
                graph.addEdge(from: v, to: u)
            }

            var checkMinDegree = 0
            var checkVtxDegree = 0
            var checkMinDegree2 = 0
            var checkVtxDegree2 = 0

            typealias Cases = DiracProperty<TestGraph>.EventCases
            let observed = DiracProperty<TestGraph>()
                .observing(Cases.minimumDegreeComputed) { _ in checkMinDegree += 1 }
                .observing(Cases.vertexDegreeChecked) { _ in checkVtxDegree += 1 }
                .observing(Cases.minimumDegreeComputed) { _ in checkMinDegree2 += 1 }
                .observing(Cases.vertexDegreeChecked) { _ in checkVtxDegree2 += 1 }

            let result = graph.hamiltonian.satisfiesDirac(using: observed)
            #expect(result, "K4 satisfies Dirac's condition")
            #expect(checkMinDegree == 1, "minimumDegreeComputed fires once per algorithm run")
            #expect(checkVtxDegree == 4, "vertexDegreeChecked fires once per vertex")
            #expect(checkMinDegree == checkMinDegree2)
            #expect(checkVtxDegree == checkVtxDegree2)
        }

        /// Repeated Ore observations compose and receive the same per-pair events.
        @Test func oreComposedObservations() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            let d = graph.addVertex()
            // K4 again — every pair is adjacent, so vertexPairChecked fires for each pair.
            for (u, v) in [(a, b), (a, c), (a, d), (b, c), (b, d), (c, d)] {
                graph.addEdge(from: u, to: v)
                graph.addEdge(from: v, to: u)
            }

            var checkCount = 0
            var checkDegSum = 0
            var checkCount2 = 0
            var checkDegSum2 = 0

            typealias Cases = OreProperty<TestGraph>.EventCases
            let observed = OreProperty<TestGraph>()
                .observing(Cases.vertexPairChecked) { _ in checkCount += 1 }
                .observing(Cases.degreeSumChecked) { _ in checkDegSum += 1 }
                .observing(Cases.vertexPairChecked) { _ in checkCount2 += 1 }
                .observing(Cases.degreeSumChecked) { _ in checkDegSum2 += 1 }

            let result = graph.hamiltonian.satisfiesOre(using: observed)
            #expect(result, "K4 satisfies Ore's condition")
            // C(4,2) = 6 pairs checked; all adjacent, so degreeSumChecked never fires.
            #expect(checkCount == 6, "vertexPairChecked fires once per unique pair")
            #expect(checkDegSum == 0, "degreeSumChecked only fires for non-adjacent pairs")
            #expect(checkCount == checkCount2)
            #expect(checkDegSum == checkDegSum2)
        }
    }

    /// Builds a graph that stores every undirected edge as two opposite arcs.
    private func undirectedGraph(vertexCount: Int, edges: [(Int, Int)]) -> AdjacencyList {
        var graph = AdjacencyList()
        let vertices = (0 ..< vertexCount).map { _ in graph.addVertex() }
        for (u, v) in edges {
            graph.addEdge(from: vertices[u], to: vertices[v])
            graph.addEdge(from: vertices[v], to: vertices[u])
        }
        return graph
    }

    /// K4 with one arc per pair, from the earlier vertex to the later one. It has a Hamiltonian path but no cycle.
    private func transitiveTournament() -> AdjacencyList {
        var graph = AdjacencyList()
        let vertices = (0 ..< 4).map { _ in graph.addVertex() }
        for i in vertices.indices {
            for j in vertices.indices where i < j {
                graph.addEdge(from: vertices[i], to: vertices[j])
            }
        }
        return graph
    }
#endif
