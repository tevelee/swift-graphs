#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Testing
    @testable import Graphs

    struct CliqueDetectionTests {

        // MARK: - Core Behavior

        @Test func emptyGraph() {
            let graph = AdjacencyList()
            let result = graph.cliques()

            #expect(result.cliqueCount == 0)
            #expect(result.maximumCliqueSize == 0)
            #expect(result.cliques.isEmpty)
            #expect(result.maximumCliques.isEmpty)
        }

        @Test func maximumCliquesKeepsEveryTieInResultOrder() {
            let result = CliqueDetectionResult(cliques: [[1], [4, 5], [2, 3], [6]])
            #expect(result.maximumCliques == [[4, 5], [2, 3]])
        }

        @Test func selfLoopsDoNotChangeMaximalCliques() {
            let graph = InlineGraph(vertices: [1, 2, 3]) { vertex in
                vertex == 3 ? [3] : [1, 2]
            }
            let result = graph.cliques()
            #expect(Set(result.cliques.map { Set($0) }) == [Set([1, 2]), Set([3])])
        }

        /// One-way edges were read from their source only. On the path 2 → 0 → 1 the answer then followed set
        /// iteration order, differed between wrappers of the same graph, and listed vertex 1 alone.
        @Test func oneWayEdgesCountInEitherDirection() {
            var graph = AdjacencyList()
            let v = (0 ..< 3).map { _ in graph.addVertex() }
            graph.addEdge(from: v[2], to: v[0])
            graph.addEdge(from: v[0], to: v[1])
            let expected = Set([Set([v[0], v[1]]), Set([v[0], v[2]])])

            #expect(Set(graph.cliques().cliques.map { Set($0) }) == expected)
            #expect(Set(graph.filterEdges { _ in true }.cliques().cliques.map { Set($0) }) == expected)
            #expect(Set(graph.memoized().cliques().cliques.map { Set($0) }) == expected)
        }

        /// Candidates and pivots came from set iteration order, which follows storage addresses, so the same
        /// call listed the cliques, and the vertices in each, in an order that changed from call to call.
        @Test func repeatedCallsListCliquesInTheSameOrder() {
            var graph = AdjacencyList()
            let v = (0 ..< 6).map { _ in graph.addVertex() }
            for (a, b) in [(0, 1), (1, 2), (2, 0), (2, 3), (3, 4), (4, 5), (5, 3), (1, 4)] {
                graph.addEdge(from: v[a], to: v[b])
                graph.addEdge(from: v[b], to: v[a])
            }
            let first = graph.cliques()
            var orders = Set<[[AdjacencyList.VertexDescriptor]]>([first.cliques])
            for size in 1 ... 20 {
                _ = [Int](repeating: size, count: size * 7)
                orders.insert(graph.cliques().cliques)
                orders.insert(graph.filterEdges { _ in true }.cliques().cliques)
                orders.insert(graph.memoized().cliques().cliques)
            }

            #expect(orders.count == 1)
            #expect(first.maximumCliques.count == 2)
        }

        @Test func singleVertex() {
            var graph = AdjacencyList()
            let vertex = graph.addVertex { $0.label = "A" }

            let result = graph.cliques()

            #expect(result.cliqueCount == 1)
            #expect(result.maximumCliqueSize == 1)
            #expect(result.cliques == [[vertex]])
        }

        @Test func twoVerticesNoEdge() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }

            let result = graph.cliques()

            #expect(result.cliqueCount == 2)
            #expect(result.maximumCliqueSize == 1)
            #expect(result.cliques.contains { Set($0) == Set([a]) })
            #expect(result.cliques.contains { Set($0) == Set([b]) })
        }

        @Test func twoVerticesWithEdge() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)

            let result = graph.cliques()

            #expect(result.cliqueCount == 1)
            #expect(result.maximumCliqueSize == 2)
            #expect(result.cliques.contains { Set($0) == Set([a, b]) })
        }

        // MARK: - Triangle Graph

        @Test func triangle() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            // Create triangle: A-B-C-A
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: c, to: a)
            graph.addEdge(from: a, to: c)

            let result = graph.cliques()

            #expect(result.cliqueCount == 1)
            #expect(result.maximumCliqueSize == 3)
            #expect(result.cliques.contains { Set($0) == Set([a, b, c]) })
        }

        // MARK: - Complete Graph

        @Test func completeK4() {
            var graph = AdjacencyList()
            let vertices = ["A", "B", "C", "D"].map { label in
                graph.addVertex { $0.label = label }
            }

            // Create complete graph K4
            for i in 0 ..< vertices.count {
                for j in 0 ..< vertices.count {
                    if i != j {
                        graph.addEdge(from: vertices[i], to: vertices[j])
                    }
                }
            }

            let result = graph.cliques()

            #expect(result.cliqueCount == 1)
            #expect(result.maximumCliqueSize == 4)
            #expect(result.cliques.contains { Set($0) == Set(vertices) })
        }

        @Test func completeK5() {
            var graph = AdjacencyList()
            let vertices = ["A", "B", "C", "D", "E"].map { label in
                graph.addVertex { $0.label = label }
            }

            // Create complete graph K5
            for i in 0 ..< vertices.count {
                for j in 0 ..< vertices.count {
                    if i != j {
                        graph.addEdge(from: vertices[i], to: vertices[j])
                    }
                }
            }

            let result = graph.cliques()

            #expect(result.cliqueCount == 1)
            #expect(result.maximumCliqueSize == 5)
            #expect(result.cliques.contains { Set($0) == Set(vertices) })
        }

        // MARK: - Complex Graph

        @Test func graphWithMultipleCliques() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            let e = graph.addVertex { $0.label = "E" }

            // Create two triangles connected by one edge
            // Triangle 1: A-B-C-A
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: c, to: a)
            graph.addEdge(from: a, to: c)

            // Triangle 2: C-D-E-C
            graph.addEdge(from: c, to: d)
            graph.addEdge(from: d, to: c)
            graph.addEdge(from: d, to: e)
            graph.addEdge(from: e, to: d)
            graph.addEdge(from: e, to: c)
            graph.addEdge(from: c, to: e)

            let result = graph.cliques()

            #expect(result.cliqueCount == 2)
            #expect(result.maximumCliqueSize == 3)
            #expect(result.cliques.contains { Set($0) == Set([a, b, c]) })
            #expect(result.cliques.contains { Set($0) == Set([c, d, e]) })
        }

        // MARK: - Result Utilities

        @Test func cliquesOfSize() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // Create two triangles
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: c, to: a)
            graph.addEdge(from: a, to: c)

            graph.addEdge(from: c, to: d)
            graph.addEdge(from: d, to: c)

            let result = graph.cliques()

            let size3Cliques = result.cliques(ofSize: 3)
            #expect(size3Cliques.count == 1)
            #expect(size3Cliques.contains { Set($0) == Set([a, b, c]) })

            let size2Cliques = result.cliques(ofSize: 2)
            #expect(size2Cliques.count == 1)
            #expect(size2Cliques.contains { Set($0) == Set([c, d]) })
        }

        @Test func membershipRespectsTheStrategyFilters() {
            let graph = InlineGraph(edges: [(1, 2), (1, 3), (2, 3), (3, 4)])
            let all = graph.cliques()
            let large = graph.cliques(using: .bronKerbosch().minimumSize(3))

            #expect(all.contains(clique: [3, 4]))
            #expect(!large.contains(clique: [3, 4]))
            #expect(large.contains(clique: [3, 2, 1]))
            #expect(!large.contains(clique: [1, 2]))
        }

        @Test func membershipRequiresTheWholeClique() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: c, to: a)
            graph.addEdge(from: a, to: c)

            let result = graph.cliques()

            #expect(result.contains(clique: Set([a, b, c])))
            #expect(!result.contains(clique: Set([a, b])))
            #expect(!result.contains(clique: Set([a, c])))
        }

        @Test func comparingAndLookingUpCliquesHashesFewVertices() {
            final class Counted: Hashable {
                var hashes = 0
                static func == (lhs: Counted, rhs: Counted) -> Bool { lhs === rhs }
                func hash(into hasher: inout Hasher) {
                    hashes += 1
                    hasher.combine(ObjectIdentifier(self))
                }
            }
            let vertices = (0 ..< 300).map { _ in Counted() }
            let cliques = stride(from: 0, to: 300, by: 3).map { Array(vertices[$0 ..< $0 + 3]) }
            let result = CliqueDetectionResult(cliques: cliques)
            func hashes(_ body: () -> Bool) -> (result: Bool, hashes: Int) {
                for vertex in vertices { vertex.hashes = 0 }
                let result = body()
                return (result, vertices.reduce(0) { $0 + $1.hashes })
            }

            let sameOrder = hashes { result == CliqueDetectionResult(cliques: cliques) }
            #expect(sameOrder.result && sameOrder.hashes == 0)
            #expect(result == CliqueDetectionResult(cliques: cliques.reversed().map { $0.reversed() }))
            #expect(result != CliqueDetectionResult(cliques: cliques.dropLast() + [[vertices[0], vertices[4], vertices[8]]]))

            // Looking up a clique rejects most of the others after one vertex.
            let last = Set(cliques[99])
            let mixed = Set([vertices[0], vertices[1], vertices[5]])
            let larger = Set(vertices[0 ..< 4])
            let found = hashes { result.contains(clique: last) }
            #expect(found.result && found.hashes <= 120)
            let missing = hashes { result.contains(clique: mixed) }
            #expect(!missing.result && missing.hashes <= 120)
            let tooLarge = hashes { result.contains(clique: larger) }
            #expect(!tooLarge.result && tooLarge.hashes == 0)
            #expect(!CliqueDetectionResult(cliques: [[vertices[0], vertices[0]]]).contains(clique: [vertices[0], vertices[1]]))
        }

        @Test func cliquesContaining() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // Create two triangles sharing vertex C
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: c, to: a)
            graph.addEdge(from: a, to: c)

            graph.addEdge(from: c, to: d)
            graph.addEdge(from: d, to: c)

            let result = graph.cliques()

            let cliquesWithC = result.cliques(containing: c)
            #expect(cliquesWithC.count == 2)
            #expect(cliquesWithC.contains { Set($0) == Set([a, b, c]) })
            #expect(cliquesWithC.contains { Set($0) == Set([c, d]) })
        }

        // MARK: - Observation Support

        @Test func observationBaseline() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: c, to: a)
            graph.addEdge(from: a, to: c)

            // Test basic functionality without an observation.
            let result = graph.cliques()

            #expect(result.cliqueCount == 1)
            #expect(result.maximumCliqueSize == 3)
            #expect(result.cliques.contains { Set($0) == Set([a, b, c]) })
        }

        // MARK: - Algorithm Comparison

        @Test func algorithmConsistency() {
            var graph = AdjacencyList()
            let vertices = ["A", "B", "C", "D", "E"].map { label in
                graph.addVertex { $0.label = label }
            }

            // Create a complex graph
            graph.addEdge(from: vertices[0], to: vertices[1])
            graph.addEdge(from: vertices[1], to: vertices[0])
            graph.addEdge(from: vertices[1], to: vertices[2])
            graph.addEdge(from: vertices[2], to: vertices[1])
            graph.addEdge(from: vertices[2], to: vertices[3])
            graph.addEdge(from: vertices[3], to: vertices[2])
            graph.addEdge(from: vertices[3], to: vertices[4])
            graph.addEdge(from: vertices[4], to: vertices[3])

            let result1 = graph.cliques()
            let result2 = graph.cliques(using: .bronKerbosch())

            #expect(result1.cliqueCount == result2.cliqueCount)
            #expect(result1.maximumCliqueSize == result2.maximumCliqueSize)
        }

        // MARK: - Observation Support

        /// Exercises all four Bron-Kerbosch events through an ordered observation chain.
        ///
        /// Graph: undirected triangle A−B−C (6 bidirectional directed edges). This graph has exactly
        /// one maximal clique: {A, B, C}.
        /// - `foundClique` fires once when the single maximal clique is reported.
        /// - `exploreClique` fires when the algorithm enters a recursive call with a growing candidate set.
        /// - `choosePivot` fires at least once when the pivot is selected to prune the search.
        /// - `backtrack` fires when the algorithm removes a vertex from the current candidate clique.
        @Test func composedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            // Undirected triangle: 6 directed edges
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: c, to: a)
            graph.addEdge(from: a, to: c)

            var explore1 = 0
            var explore2 = 0
            var found1 = 0
            var found2 = 0
            var pivot1 = 0
            var pivot2 = 0
            var back1 = 0
            var back2 = 0

            typealias Cases = BronKerbosch<AdjacencyList>.EventCases
            let algorithm = BronKerbosch<AdjacencyList>()
                .observing(Cases.cliqueExplorationStarted) { _ in explore1 += 1 }
                .observing(Cases.cliqueFound) { _ in found1 += 1 }
                .observing(Cases.pivotChosen) { _ in pivot1 += 1 }
                .observing(Cases.cliqueBacktracked) { _ in back1 += 1 }
                .observing(Cases.cliqueExplorationStarted) { _ in explore2 += 1 }
                .observing(Cases.cliqueFound) { _ in found2 += 1 }
                .observing(Cases.pivotChosen) { _ in pivot2 += 1 }
                .observing(Cases.cliqueBacktracked) { _ in back2 += 1 }
            _ = algorithm.cliques(in: graph, observation: nil)

            #expect(found1 == 1, "foundClique fires exactly once for the triangle {A,B,C}")
            #expect(found2 == 1)
            #expect(explore1 >= 1, "exploreClique fires as the algorithm recurses into candidate sets")
            #expect(explore2 >= 1)
            #expect(pivot1 >= 1, "choosePivot fires at least once per recursive call")
            #expect(pivot2 >= 1)
            #expect(back1 >= 1, "backtrack fires when removing a vertex from the current clique")
            #expect(back2 >= 1)
            // Both ordered observation groups must see identical event counts.
            #expect(found1 == found2)
            #expect(explore1 == explore2)
            #expect(pivot1 == pivot2)
            #expect(back1 == back2)
        }
    }
#endif
