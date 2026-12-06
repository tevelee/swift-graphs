#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @testable import Graphs
    import Testing

    struct JohnsonAlgorithmTests {

        // MARK: - Core Behavior

        @Test func johnsonBasic() {
            var graph = AdjacencyList()

            // Create a simple test graph: A -> B -> C
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            graph.addEdge(from: a, to: b) { $0.weight = 2 }
            graph.addEdge(from: b, to: c) { $0.weight = 3 }

            let result = graph.shortestPathsForAllPairs(using: .johnson(edgeWeight: .property(\.weight)))

            // Test some known shortest paths
            #expect(result.distance(from: a, to: c) == 5.0)  // A -> B -> C (2 + 3 = 5)
            #expect(result.distance(from: a, to: b) == 2.0)  // A -> B
            #expect(result.distance(from: a, to: a) == 0.0)  // Self-loop
            #expect(result.distance(from: b, to: c) == 3.0)  // B -> C
        }

        @Test func johnsonHandlesNegativeWeights() {
            var graph = AdjacencyList()

            // Create a graph with negative weights: A -> B -> C with negative edge
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            graph.addEdge(from: a, to: b) { $0.weight = 1 }
            graph.addEdge(from: b, to: c) { $0.weight = -2 }
            graph.addEdge(from: a, to: c) { $0.weight = 3 }

            let result = graph.shortestPathsForAllPairs(using: .johnson(edgeWeight: .property(\.weight)))

            // Test shortest paths with negative weights
            #expect(result.distance(from: a, to: c) == -1.0)  // A -> B -> C (1 + (-2) = -1)
            #expect(result.distance(from: a, to: b) == 1.0)  // A -> B
            #expect(result.distance(from: b, to: c) == -2.0)  // B -> C
        }

        @Test func johnsonComplex() {
            var graph = AdjacencyList()

            // Create a more complex graph with multiple paths and negative weights
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            graph.addEdge(from: a, to: b) { $0.weight = 1 }
            graph.addEdge(from: a, to: c) { $0.weight = 4 }
            graph.addEdge(from: b, to: c) { $0.weight = -2 }
            graph.addEdge(from: b, to: d) { $0.weight = 7 }
            graph.addEdge(from: c, to: d) { $0.weight = 1 }

            let result = graph.shortestPathsForAllPairs(using: .johnson(edgeWeight: .property(\.weight)))

            // Test shortest paths
            #expect(result.distance(from: a, to: d) == 0.0)  // A -> B -> C -> D (1 + (-2) + 1 = 0)
            #expect(result.distance(from: a, to: c) == -1.0)  // A -> B -> C (1 + (-2) = -1)
            #expect(result.distance(from: b, to: d) == -1.0)  // B -> C -> D (-2 + 1 = -1)
        }

        // MARK: - Edge Cases

        @Test func johnsonHandlesUnreachableVertex() {
            var graph = AdjacencyList()

            // Create disconnected components
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            graph.addEdge(from: a, to: b) { $0.weight = 1 }
            graph.addEdge(from: c, to: d) { $0.weight = 2 }
            // No connection between A-B and C-D components

            let result = graph.shortestPathsForAllPairs(using: .johnson(edgeWeight: .property(\.weight)))

            // Test unreachable paths
            #expect(result.distance(from: a, to: c) == .infinite)
            #expect(result.distance(from: a, to: d) == .infinite)
            #expect(result.distance(from: b, to: c) == .infinite)
            #expect(result.distance(from: b, to: d) == .infinite)

            // Test reachable paths
            #expect(result.distance(from: a, to: b) == 1.0)
            #expect(result.distance(from: c, to: d) == 2.0)
        }

        @Test func johnsonHandlesSingleVertex() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }

            let result = graph.shortestPathsForAllPairs(using: .johnson(edgeWeight: .property(\.weight)))

            #expect(result.distance(from: a, to: a) == 0.0)
        }

        @Test func johnsonHandlesEmptyGraph() {
            let graph = AdjacencyList()

            let result = graph.shortestPathsForAllPairs(using: .johnson(edgeWeight: .property(\.weight)))

            #expect(result.distances.isEmpty)
        }

        @Test func johnsonAllPairsDistances_allBackends() {
            func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
            where
                G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues,
                G.VertexDescriptor: Hashable
            {
                let a = graph.addVertex { $0.label = "A" }
                let b = graph.addVertex { $0.label = "B" }
                let c = graph.addVertex { $0.label = "C" }
                graph.addEdge(from: a, to: b) { $0.weight = 2 }
                graph.addEdge(from: b, to: c) { $0.weight = 3 }
                graph.addEdge(from: a, to: c) { $0.weight = 10 }  // longer direct path

                let result = graph.shortestPathsForAllPairs(using: .johnson(edgeWeight: .property(\.weight)))

                #expect(result.distance(from: a, to: b) == 2.0, "[\(backend)] a→b costs 2")
                #expect(result.distance(from: a, to: c) == 5.0, "[\(backend)] a→b→c (5) beats a→c (10)")
                #expect(result.distance(from: b, to: c) == 3.0, "[\(backend)] b→c costs 3")
                #expect(result.distance(from: a, to: a) == 0.0, "[\(backend)] self-distance is 0")
                #expect(result.distance(from: c, to: a) == .infinite, "[\(backend)] no path c→a")
            }
            var g1 = AdjacencyList()
            check(&g1, "default")
            var g4 = AdjacencyMatrix()
            check(&g4, "Matrix")
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                var g2 = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges())
                check(&g2, "CSR")
                var g3 = StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges())
                check(&g3, "COO")
            #endif
        }

        @Test func emptyGraphCompletesWithoutReportingANegativeCycle() {
            let graph = AdjacencyList()
            var events = 0
            let algorithm = Johnson<AdjacencyList, Double>(edgeWeight: .property(\.weight))
                .observing { _ in events += 1 }
            let result = graph.shortestPathsForAllPairs(using: algorithm)

            #expect(result.distances.isEmpty)
            #expect(events == 0)
        }

        @Test func disconnectedNegativeCycleIsOnlyReachableFromJohnsonsSuperSource() {
            var graph = AdjacencyList()
            let isolated = graph.addVertex()
            let vertex = graph.addVertex()
            graph.addEdge(from: vertex, to: vertex) { $0.weight = -1 }

            let singleSource = BellmanFord(on: graph, edgeWeight: .property(\.weight)).shortestPathsFromSource(isolated)
            #expect(!singleSource.hasNegativeCycle)
            #expect(singleSource.distances[vertex] == .infinite)

            var cycles = 0
            let algorithm = Johnson<AdjacencyList, Double>(edgeWeight: .property(\.weight))
                .observing { if case .negativeCycleDetected = $0 { cycles += 1 } }
            let result = graph.shortestPathsForAllPairs(using: algorithm)

            #expect(result.distances.isEmpty)
            #expect(cycles == 1)
        }

        @Test func johnsonDetectsNegativeCycle() {
            var graph = AdjacencyList()

            // Create a graph with a negative cycle: A -> B -> C -> A
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            graph.addEdge(from: a, to: b) { $0.weight = 1 }
            graph.addEdge(from: b, to: c) { $0.weight = 1 }
            graph.addEdge(from: c, to: a) { $0.weight = -3 }  // Creates negative cycle

            let result = graph.shortestPathsForAllPairs(using: .johnson(edgeWeight: .property(\.weight)))

            // Johnson's algorithm should detect the negative cycle and return empty result
            #expect(result.distances.isEmpty)
        }

        // MARK: - Direct API Coverage

        /// Calls the `shortestPathsForAllPairs(in:)` no-argument conformance method (lines 231–233 in
        /// Johnson.swift) directly on a `Johnson` instance, bypassing the `graph.shortestPathsForAllPairs(using:)`
        /// graph extension which calls the `observation: nil` overload explicitly.
        @Test func johnsonShortestPathsForAllPairsNoArgConvenienceMethod() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b) { $0.weight = 2.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 3.0 }

            // Call the no-arg ShortestPathsForAllPairsAlgorithm conformance method directly
            let result = Johnson<AdjacencyList, Double>(edgeWeight: .property(\.weight))
                .shortestPathsForAllPairs(in: graph)

            #expect(result.distance(from: a, to: c) == 5.0, "a→b→c costs 2+3=5")
            #expect(result.distance(from: a, to: b) == 2.0, "a→b costs 2")
        }

        // MARK: - Observation Support

        @Test func composedObservationsReceiveAllEventsInOrder() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b) { $0.weight = 2 }
            graph.addEdge(from: b, to: c) { $0.weight = 3 }

            var dijkstraStarts1 = 0
            var dijkstraStarts2 = 0
            var dijkstraCompletes1 = 0
            var dijkstraCompletes2 = 0
            var observationOrder: [Int] = []

            let algorithm = Johnson<AdjacencyList, Double>(edgeWeight: .property(\.weight))
                .observing { event in
                    observationOrder.append(1)
                    switch event {
                        case .dijkstraStarted: dijkstraStarts1 += 1
                        case .dijkstraCompleted: dijkstraCompletes1 += 1
                        default: break
                    }
                }
                .observing { event in
                    observationOrder.append(2)
                    switch event {
                        case .dijkstraStarted: dijkstraStarts2 += 1
                        case .dijkstraCompleted: dijkstraCompletes2 += 1
                        default: break
                    }
                }
            _ = graph.shortestPathsForAllPairs(using: algorithm)

            // Johnson runs one Dijkstra per vertex (3 vertices → 3 starts and 3 completes each)
            #expect(dijkstraStarts1 == 3)
            #expect(dijkstraStarts2 == 3)
            #expect(dijkstraCompletes1 == 3)
            #expect(dijkstraCompletes2 == 3)
            #expect(observationOrder.enumerated().allSatisfy { index, value in value == (index % 2) + 1 })
            #expect(dijkstraStarts1 == dijkstraStarts2)
            #expect(dijkstraCompletes1 == dijkstraCompletes2)
        }
    }
#endif
