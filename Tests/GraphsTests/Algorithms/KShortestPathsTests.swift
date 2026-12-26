#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @testable import Graphs
    import Testing

    struct KShortestPathsTests {

        // MARK: - Core Behavior

        @Test func yenFindsShortestPath() throws {
            var graph = AdjacencyList()

            // Create a simple test graph: A -> B -> C
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            graph.addEdge(from: a, to: b) { $0.weight = 2 }
            graph.addEdge(from: b, to: c) { $0.weight = 3 }

            let paths = graph.kShortestPaths(from: a, to: c, k: 3, using: .yen(weight: .nonnegative(.property(\.weight))))

            #expect(paths.count == 1)

            // First path should be the shortest
            let firstPath = try #require(paths.first)
            #expect(firstPath.vertices.count == 3)
            #expect(firstPath.vertices.first == a)
            #expect(firstPath.vertices.last == c)
        }

        @Test func yenFindsMultiplePaths() {
            var graph = AdjacencyList()

            // Create a graph with multiple paths from A to D
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // Path 1: A -> B -> D (weight 3)
            graph.addEdge(from: a, to: b) { $0.weight = 1 }
            graph.addEdge(from: b, to: d) { $0.weight = 2 }

            // Path 2: A -> C -> D (weight 4)
            graph.addEdge(from: a, to: c) { $0.weight = 2 }
            graph.addEdge(from: c, to: d) { $0.weight = 2 }

            // Path 3: A -> B -> C -> D (weight 5)
            graph.addEdge(from: b, to: c) { $0.weight = 2 }

            let paths = graph.kShortestPaths(from: a, to: d, k: 3, using: .yen(weight: .nonnegative(.property(\.weight))))

            #expect(paths.count >= 1)

            // Verify paths are in order of increasing cost
            for i in 0 ..< (paths.count - 1) {
                let currentPath = paths[i]
                let nextPath = paths[i + 1]

                // Calculate total cost for each path
                let currentCost = calculatePathCost(currentPath, in: graph)
                let nextCost = calculatePathCost(nextPath, in: graph)

                #expect(currentCost <= nextCost)
            }
        }

        @Test func yenRanksLooplessPathsByTheirCompleteEdgeSequence() {
            var graph = AdjacencyList()
            let s = graph.addVertex()
            let r = graph.addVertex()
            let a = graph.addVertex()
            let t = graph.addVertex()
            let sr1 = graph.addEdge(from: s, to: r) { $0.weight = 5 }!
            let sr2 = graph.addEdge(from: s, to: r) { $0.weight = 6 }!
            let rt = graph.addEdge(from: r, to: t) { $0.weight = 1 }!
            let sa = graph.addEdge(from: s, to: a) { $0.weight = 2 }!
            let at = graph.addEdge(from: a, to: t) { $0.weight = 6 }!
            let ra = graph.addEdge(from: r, to: a) { $0.weight = 2 }!
            graph.addEdge(from: r, to: s) { $0.weight = 0 }
            graph.addEdge(from: a, to: a) { $0.weight = 0 }

            let algorithm = Yen<AdjacencyList, Nonnegative<Double>>(weight: .nonnegative(.property(\.weight)))
                .observing(Yen<AdjacencyList, Nonnegative<Double>>.EventCases.candidateAdded) { candidate in
                    #expect(candidate.cost == .finite(candidate.path.edges.reduce(0.0) { $0 + graph[$1].weight }))
                }
            let paths = graph.kShortestPaths(from: s, to: t, k: 10, using: algorithm)
            #expect(paths.map(\.edges) == [[sr1, rt], [sr2, rt], [sa, at], [sr1, ra, at], [sr2, ra, at]])
            for path in paths {
                #expect(path.vertices == [s] + path.edges.compactMap(graph.destination))
                #expect(Array(path.vertices.dropLast()) == path.edges.compactMap(graph.source))
                #expect(Set(path.vertices).count == path.vertices.count)
            }
            #expect(graph.kShortestPaths(from: s, to: t, k: 0, using: algorithm).isEmpty)
            #expect(graph.kShortestPaths(from: s, to: t, k: -1, using: algorithm).isEmpty)
        }

        @Test func yenAccumulatesFloatingPointSpurCostsFromTheRoot() {
            var graph = AdjacencyList()
            let source = graph.addVertex()
            let spur = graph.addVertex()
            let via = graph.addVertex()
            let target = graph.addVertex()
            let prefix = Double(1 << 53)
            graph.addEdge(from: source, to: spur) { $0.weight = prefix }
            graph.addEdge(from: spur, to: target) { $0.weight = 0 }
            graph.addEdge(from: spur, to: via) { $0.weight = 1 }
            graph.addEdge(from: via, to: target) { $0.weight = 1 }

            var candidateCosts: [Cost<Double>] = []
            let algorithm = Yen<AdjacencyList, Nonnegative<Double>>(weight: .nonnegative(.property(\.weight)))
                .observing(Yen<AdjacencyList, Nonnegative<Double>>.EventCases.candidateAdded) { candidate in
                    candidateCosts.append(candidate.cost)
                }
            let paths = graph.kShortestPaths(from: source, to: target, k: 2, using: algorithm)
            #expect(paths.count == 2)
            #expect(paths.map { $0.edges.reduce(0.0) { $0 + graph[$1].weight } } == [prefix, prefix])
            #expect(candidateCosts == [.finite(prefix)])
        }

        #if !(os(macOS) && arch(x86_64))
            @available(macOS 11, iOS 14, macCatalyst 14, tvOS 14, watchOS 7, *)
            @Test func yenRanksRoutesWhoseCostsHaveFewSignificantBits() {
                // Two rows of vertices. Every cost up to 2,048 is exact, but adding from the
                // destination across more than 32 vertices is too coarse to rule out a route.
                let length = 60
                func ladder<Value>(_ cost: (Int) -> Value) -> WeightedGraph<Int, Value> {
                    WeightedGraph {
                        for i in 0 ..< length {
                            (2 * i, 2 * i + 2, cost(1 + i * 7 % 5))
                            (2 * i + 1, 2 * i + 3, cost(1 + i * 5 % 7))
                            (2 * i, 2 * i + 1, cost(1 + i * 3 % 4))
                            (2 * i + 1, 2 * i, cost(1 + i * 11 % 3))
                        }
                    }
                }
                let exact = ladder { UInt($0) }
                let coarse = ladder { Float16($0) }
                let expected = exact.kShortestPaths(from: 0, to: 2 * length, k: 40, using: .yen(weight: .value))
                let paths = coarse.kShortestPaths(from: 0, to: 2 * length, k: 40, using: .yen(weight: .nonnegative(.value)))
                #expect(expected.count == 40)
                #expect(paths.map { $0.edges.reduce(0) { $0 + UInt(coarse[$1]) } } == expected.map { $0.edges.reduce(0) { $0 + exact[$1] } })
            }
        #endif

        @Test func yenRanksRoutesOfAnInfiniteGraph() {
            struct Cell: Hashable { let x, y: Int }
            let plane = LazyIncidenceGraph<Cell, SimpleEdge<Cell>, [SimpleEdge<Cell>]> { cell in
                [(1, 0), (0, 1), (-1, 0), (0, -1)].map { x, y in
                    SimpleEdge(source: cell, destination: Cell(x: cell.x + x, y: cell.y + y))
                }
            }
            // Three steps right and two up have ten orders. A detour adds two steps.
            let paths = plane.kShortestPaths(from: Cell(x: 0, y: 0), to: Cell(x: 3, y: 2), k: 60, using: .yen(weight: .unit))
            #expect(paths.map(\.edges.count) == Array(repeating: 5, count: 10) + Array(repeating: 7, count: 50))
            #expect(Set(paths.map(\.vertices)).count == 60)
        }

        @Test func yenWithSingleAvailablePath() throws {
            var graph = AdjacencyList()

            // Create a graph with only one path
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            graph.addEdge(from: a, to: b) { $0.weight = 1 }
            graph.addEdge(from: b, to: c) { $0.weight = 2 }

            let paths = graph.kShortestPaths(from: a, to: c, k: 5, using: .yen(weight: .nonnegative(.property(\.weight))))

            #expect(paths.count == 1)
            let path = try #require(paths.first)
            #expect(path.vertices.count == 3)
            #expect(path.vertices.first == a)
            #expect(path.vertices.last == c)
        }

        @Test func yenReturnsEmptyWhenNoPath() {
            var graph = AdjacencyList()

            // Create disconnected components
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            graph.addEdge(from: a, to: b) { $0.weight = 1 }
            graph.addEdge(from: c, to: d) { $0.weight = 2 }
            // No connection between A-B and C-D components

            let paths = graph.kShortestPaths(from: a, to: d, k: 3, using: .yen(weight: .nonnegative(.property(\.weight))))

            #expect(paths.isEmpty)
        }

        @Test func yenHandlesSameSourceAndDestination() {
            var graph = AdjacencyList()

            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }

            graph.addEdge(from: a, to: b) { $0.weight = 1 }

            let paths = graph.kShortestPaths(from: a, to: a, k: 3, using: .yen(weight: .nonnegative(.property(\.weight))))

            #expect(paths.isEmpty)
        }

        @Test func yenWithKExceedingAvailablePaths() {
            var graph = AdjacencyList()

            // Create a graph with only one path
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            graph.addEdge(from: a, to: b) { $0.weight = 1 }
            graph.addEdge(from: b, to: c) { $0.weight = 2 }

            let paths = graph.kShortestPaths(from: a, to: c, k: 10, using: .yen(weight: .nonnegative(.property(\.weight))))

            #expect(paths.count == 1)  // Only one path available
        }

        // MARK: - Multi-Backend Coverage

        @Test func shortestPathCount_allBackends() {
            func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
            where
                G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues,
                G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable
            {
                let a = graph.addVertex { $0.label = "A" }
                let b = graph.addVertex { $0.label = "B" }
                let c = graph.addVertex { $0.label = "C" }
                let d = graph.addVertex { $0.label = "D" }
                // Two paths a→d: via b (1+2=3) and via c (4+1=5)
                graph.addEdge(from: a, to: b) { $0.weight = 1 }
                graph.addEdge(from: b, to: d) { $0.weight = 2 }
                graph.addEdge(from: a, to: c) { $0.weight = 4 }
                graph.addEdge(from: c, to: d) { $0.weight = 1 }

                let paths = graph.kShortestPaths(from: a, to: d, k: 3, using: .yen(weight: .nonnegative(.property(\.weight))))

                #expect(paths.count == 2, "[\(backend)] exactly 2 simple paths from a to d")
                // Paths must be returned in ascending cost order
                if paths.count == 2 {
                    let cost1 = paths[0].edges.reduce(0.0) { $0 + graph[$1].weight }
                    let cost2 = paths[1].edges.reduce(0.0) { $0 + graph[$1].weight }
                    #expect(cost1 <= cost2, "[\(backend)] paths must be in ascending cost order")
                    #expect(cost1 == 3.0, "[\(backend)] cheapest path a→b→d costs 3")
                    #expect(cost2 == 5.0, "[\(backend)] second path a→c→d costs 5")
                }
            }
            var g1 = AdjacencyList()
            check(&g1, "default")
            var g4 = AdjacencyMatrix()
            check(&g4, "Matrix")
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                var g2 = AdjacencyList.CSR.Indexed()
                check(&g2, "CSR")
                var g3 = AdjacencyList.COO.Indexed()
                check(&g3, "COO")
            #endif
        }

        // MARK: - Observation Support

        @Test func composedObservationsReceiveAllEventsInOrder() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b) { $0.weight = 1 }
            graph.addEdge(from: b, to: c) { $0.weight = 2 }

            var pathsFound1 = 0
            var pathsFound2 = 0
            var observationOrder: [Int] = []

            let algorithm = Yen<AdjacencyList, Nonnegative<Double>>(weight: .nonnegative(.property(\.weight)))
                .observing(Yen<AdjacencyList, Nonnegative<Double>>.EventCases.pathFound) { _ in
                    pathsFound1 += 1
                    observationOrder.append(1)
                }
                .observing(Yen<AdjacencyList, Nonnegative<Double>>.EventCases.pathFound) { _ in
                    pathsFound2 += 1
                    observationOrder.append(2)
                }
            let paths = graph.kShortestPaths(from: a, to: c, k: 3, using: algorithm)

            #expect(paths.count == 1)  // only one simple path: a→b→c
            #expect(pathsFound1 == 1)
            #expect(pathsFound2 == 1)
            #expect(pathsFound1 == pathsFound2)
            #expect(observationOrder == [1, 2])
        }

        private func calculatePathCost<Graph: IncidenceGraph & EdgePropertyGraph>(
            _ path: GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>,
            in graph: Graph
        ) -> Double where Graph.VertexDescriptor: Hashable {
            var totalCost = 0.0
            for edge in path.edges {
                let weight = graph[edge].weight
                totalCost += weight
            }
            return totalCost
        }
    }
#endif
