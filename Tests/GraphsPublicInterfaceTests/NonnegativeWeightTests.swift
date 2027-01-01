#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    private enum Toll: EdgeProperty { static let defaultValue = Nonnegative(1.5) }

    extension EdgePropertyValues {
        fileprivate var toll: Nonnegative<Double> {
            get { self[Toll.self] }
            set { self[Toll.self] = newValue }
        }
    }

    struct NonnegativeWeightTests {
        private typealias Network = KeyedGraph<String, NoValue, Int>

        private static func network(_ edges: [(String, String, Int)]) -> Network {
            var graph = Network()
            for (source, destination, weight) in edges {
                graph.addVertex(source)
                graph.addVertex(destination)
                graph.addEdge(from: source, to: destination, value: weight)
            }
            return graph
        }

        /// Signed types are rejected while compiling, which `Verification/check-public-api` covers.
        @Test func unsignedAndCheckedTypesAreNonnegativeWeights() {
            let unsigned: [Any.Type] = [UInt.self, UInt8.self, UInt16.self, UInt32.self, UInt64.self, Nonnegative<Int>.self, Nonnegative<Double>.self]
            let rejected = unsigned.filter { !($0 is any NonnegativeWeight.Type) }
            #expect(rejected.isEmpty)
        }

        #if compiler(>=6.0)
            @Test func wideWeightsKeepTheirFullRange() {
                if #available(macOS 15, iOS 18, watchOS 11, tvOS 18, visionOS 2, *) {
                    let high = UInt128(UInt64.max) + 1
                    let graph = WeightedGraph<Int, UInt128> {
                        (0, 1, high)
                        (1, 2, high)
                        (0, 2, .max)
                        (2, 3, .max)
                        (0, 4, .max)
                        (4, 5, 1)
                    }
                    let distances = graph.shortestDistances(from: 0, using: .dijkstra())
                    #expect(distances[2] == high * 2)
                    #expect(distances[3] == nil)
                    #expect(distances[4] == UInt128.max)
                    #expect(distances[5] == nil)
                    #expect(graph.shortestPath(from: 0, to: 2, weight: .value)?.vertices == [0, 1, 2])

                    let signed = WeightedGraph<Int, Int128> { (0, 1, .max) }
                    #expect(signed.shortestDistance(from: 0, to: 1, weight: .nonnegative(.value)) == Int128.max)
                }
            }
        #endif

        @Test func dijkstraSkipsOverflowingDetours() {
            let graph = Self.network([("s", "a", 1), ("a", "t", .max), ("s", "b", 2), ("b", "t", 2)])
            let weight = CostDefinition<Network, Nonnegative<Int>>.nonnegative(.value { $0 })
            #expect(graph.shortestPath(from: "s", to: "t", using: .dijkstra(weight: weight))?.vertices == ["s", "b", "t"])
            #expect(graph.shortestDistances(from: "s", using: .dijkstra(weight: weight))["t"] == 4)
        }

        @Test func dijkstraKeepsExactMaximumAndSkipsUnrepresentableDistances() {
            let graph = Self.network([("s", "a", 254), ("a", "b", 1), ("b", "c", 1), ("b", "d", 0)])
            let weight = CostDefinition<Network, UInt8>.value { UInt8($0) }
            let distances = graph.shortestDistances(from: "s", using: .dijkstra(weight: weight))
            #expect(distances["b"] == UInt8.max)
            #expect(distances["d"] == UInt8.max)
            #expect(distances["c"] == nil)
            #expect(graph.shortestPath(from: "s", to: "c", using: .dijkstra(weight: weight)) == nil)
        }

        @Test func backtrackingSkipsOverflowWithoutLosingTiedPaths() {
            let graph = Self.network([("s", "a", 1), ("a", "t", 255), ("s", "b", 2), ("b", "t", 2), ("s", "t", 4)])
            let weight = CostDefinition<Network, UInt8>.value { UInt8($0) }
            let paths = graph.allShortestPaths(from: "s", to: "t", weight: weight)
            #expect(Set(paths.map(\.vertices)) == [["s", "b", "t"], ["s", "t"]])
        }

        @Test func aStarSkipsOverflowingDetours() {
            let graph = Self.network([("s", "a", 1), ("a", "t", 255), ("s", "b", 2), ("b", "t", 2)])
            let weight = CostDefinition<Network, UInt8>.value { UInt8($0) }
            let distance = graph.shortestDistance(from: "s", until: { $0 == "t" }, using: .aStar(weight: weight, heuristic: .init { _, _ in UInt8.zero }))
            #expect(distance == 4)
        }

        @Test func contractionSkipsOverflowingShortcutsAndMeetings() {
            let graph = Self.network([("s", "a", 1), ("a", "t", 255), ("s", "b", 2), ("b", "t", 2), ("a", "x", 254)])
            let weight = CostDefinition<Network, UInt8>.value { UInt8($0) }
            for order in ["asbtx", "sbxta", "tbxas", ""] {
                let ranks = Dictionary(uniqueKeysWithValues: order.enumerated().map { (String($0.element), $0.offset) })
                let hierarchy = graph.contractionHierarchy(weight: weight, vertexRank: order.isEmpty ? nil : { ranks[$0] ?? 0 })
                #expect(hierarchy.shortestDistance(from: "s", to: "t") == 4)
                #expect(hierarchy.shortestPath(from: "s", to: "t")?.vertices == ["s", "b", "t"])
                #expect(hierarchy.shortestDistance(from: "s", to: "x") == UInt8.max)
                #expect(hierarchy.shortestPath(from: "s", to: "x")?.vertices == ["s", "a", "x"])
            }
        }

        @Test func aStarHandlesAnOverflowingPriorityWithAConsistentHeuristic() {
            let graph = Self.network([("s", "a", .max), ("a", "t", 1), ("s", "b", 2), ("b", "t", 2)])
            let weight = CostDefinition<Network, Nonnegative<Int>>.nonnegative(.value { $0 })
            let heuristic = Heuristic<Network, Int> { vertex, _ in vertex == "a" ? 1 : 0 }
            #expect(graph.shortestDistance(from: "s", until: { $0 == "t" }, using: .aStar(weight: weight, heuristic: heuristic)) == 4)
            #expect(graph.shortestPath(from: "s", to: "t", using: .aStar(weight: weight, heuristic: heuristic))?.vertices == ["s", "b", "t"])
            let order = Array(graph.search(from: "s", using: .aStar(weight: weight, heuristic: heuristic)).map(\.currentVertex))
            #expect(order == ["s", "b", "t", "a"])
        }

        @Test func floydWarshallSkipsOverflowingCycles() {
            let graph = Self.network([("a", "b", 200), ("b", "a", 200)])
            let weight = CostDefinition<Network, UInt8>.value { UInt8($0) }
            let distances = graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight))
            #expect(distances.distance(from: "a", to: "a") == .finite(0))
            #expect(distances.distance(from: "a", to: "b") == .finite(200))
            #expect(distances.distance(from: "b", to: "a") == .finite(200))
        }

        @Test func bellmanFordSkipsOverflowingReturnEdges() {
            let graph = Self.network([("a", "b", 200), ("b", "a", 200)])
            let weight = CostDefinition<Network, UInt8>.value { UInt8($0) }
            let distances = graph.shortestPaths(from: "a", using: .bellmanFord(weight: weight))
            #expect(distances.distance(to: "a") == .finite(0))
            #expect(distances.distance(to: "b") == .finite(200))
        }

        @Test func spfaSkipsOverflowingReturnEdges() {
            let graph = Self.network([("a", "b", 200), ("b", "a", 200)])
            let weight = CostDefinition<Network, UInt8>.value { UInt8($0) }
            let distances = graph.shortestPaths(from: "a", using: .spfa(weight: weight))
            #expect(distances.distance(to: "a") == .finite(0))
            #expect(distances.distance(to: "b") == .finite(200))
        }

        @Test func bellmanFordAndJohnsonDetectCyclesBeyondTheSignedRange() {
            let graph = Self.network([("s", "a", 0), ("a", "b", -100), ("b", "a", 10), ("x", "y", -128)])
            let weight = CostDefinition<Network, Int8>.value { Int8($0) }
            #expect(graph.shortestPaths(from: "s", using: .bellmanFord(weight: weight)).hasNegativeCycle)
            let isolated = graph.shortestPaths(from: "x", using: .bellmanFord(weight: weight))
            #expect(!isolated.hasNegativeCycle)
            #expect(isolated.distance(to: "y") == .finite(.min))
            #expect(graph.shortestPathsForAllPairs(using: .johnson(weight: weight)).distances.isEmpty)
        }

        @Test func bellmanFordPreservesPredecessorsAcrossOutOfRangePrefixes() {
            let graph = Self.network([("s", "a", 100), ("a", "b", 50), ("b", "t", -100)])
            let weight = CostDefinition<Network, Int8>.value { Int8($0) }
            let result = graph.shortestPaths(from: "s", using: .bellmanFord(weight: weight))
            #expect(!result.hasNegativeCycle)
            #expect(result.distance(to: "t") == .finite(50))
            #expect(result.path(to: "t", in: graph)?.vertices == ["s", "a", "b", "t"])
        }

        @Test func spfaDistinguishesUnderflowFromReachableNegativeCycles() {
            let graph = Self.network([("s", "a", 0), ("a", "b", -100), ("b", "a", 10), ("x", "y", -128), ("y", "z", -1), ("z", "t", 2)])
            let weight = CostDefinition<Network, Int8>.value { Int8($0) }
            #expect(graph.shortestPaths(from: "s", using: .spfa(weight: weight)).hasNegativeCycle)
            let isolated = graph.shortestPaths(from: "x", using: .spfa(weight: weight))
            #expect(!isolated.hasNegativeCycle)
            #expect(isolated.distance(to: "t") == .finite(-127))
            #expect(isolated.path(to: "t", in: graph)?.vertices == ["x", "y", "z", "t"])
        }

        @Test(arguments: [-1, 1])
        func floydWarshallCombinesOutOfRangeSubpaths(_ sign: Int) {
            let graph = Self.network([("s", "a", sign * 100), ("a", "b", sign * 50), ("b", "t", -sign * 100)])
            let weight = CostDefinition<Network, Int8>.value { Int8($0) }
            let result = graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight))
            #expect(result.distance(from: "s", to: "t") == .finite(Int8(sign * 50)))
            #expect(result.path(from: "s", to: "t", in: graph)?.vertices == ["s", "a", "b", "t"])
        }

        @Test(arguments: [-1, 1])
        func johnsonRestoresDistancesAcrossOutOfRangePotentials(_ sign: Int) {
            let graph = Self.network([("s", "a", sign * 100), ("a", "b", sign * 50), ("b", "t", -sign * 100)])
            let weight = CostDefinition<Network, Int8>.value { Int8($0) }
            let result = graph.shortestPathsForAllPairs(using: .johnson(weight: weight))
            #expect(result.distance(from: "s", to: "t") == .finite(Int8(sign * 50)))
            #expect(result.path(from: "s", to: "t", in: graph)?.vertices == ["s", "a", "b", "t"])
        }

        @Test func unsignedWeightsNeedNoMark() {
            let graph = Self.network([("a", "b", 2), ("b", "c", 3), ("a", "c", 9)])
            let weight = CostDefinition<Network, UInt>.value { UInt($0) }
            #expect(graph.shortestPath(from: "a", to: "c", weight: weight)?.vertices == ["a", "b", "c"])
            #expect(graph.shortestDistance(from: "a", until: { $0 == "c" }, using: .dijkstra(weight: weight)) == UInt(5))
            #expect(graph.shortestPath(from: "a", to: "c", using: .dijkstra(weight: .unit))?.vertices == ["a", "c"])
        }

        /// Marking the weights changes no other type: distances, costs and heuristics stay in the marked type.
        @Test func distancesKeepTheMarkedType() {
            let graph = Self.network([("a", "b", 2), ("b", "c", 3), ("a", "c", 9)])
            let weight = CostDefinition<Network, Nonnegative<Int>>.nonnegative(.value { $0 })
            let distance: Int? = graph.shortestDistance(from: "a", until: { $0 == "c" }, using: .dijkstra(weight: weight))
            #expect(distance == 5)
            let remaining: [String: Int] = ["a": 4, "b": 3, "c": 0]
            let estimated: Int? = graph.shortestDistance(
                from: "a",
                until: { $0 == "c" },
                using: .aStar(weight: weight, heuristic: .init { vertex, _ in remaining[vertex] ?? 0 })
            )
            #expect(estimated == 5)
            let distances = graph.shortestDistances(from: "a", using: .dijkstra(weight: weight))
            let toC: Int? = distances["c"]
            #expect(toC == 5)
            let settled: [Int] = graph.search(from: "a", using: .dijkstra(weight: weight)).map { $0.currentDistance() }
            #expect(settled == [0, 2, 5])
            var total: Cost<Int>?
            let path = graph.shortestPath(
                from: "a",
                to: "c",
                using: .bidirectionalDijkstra(weight: weight).observing { if case .meetingFound(let meeting) = $0 { total = meeting.distance } }
            )
            #expect(path?.vertices == ["a", "b", "c"])
            #expect(total == .finite(5))
        }

        /// A property that stores nonnegative values is checked when it is written, so reading it needs no mark.
        @Test func storedNonnegativeValuesNeedNoMark() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            let edges = [graph.addEdge(from: a, to: c), graph.addEdge(from: a, to: b), graph.addEdge(from: b, to: c)]
            graph[try #require(edges[0])].toll = Nonnegative(4)
            let distance = graph.shortestDistance(from: a, until: { $0 == c }, using: .dijkstra(weight: .property(\.toll)))
            #expect(distance == 3.0)
        }

        /// Johnson's algorithm supports negative weights, and uses Dijkstra's algorithm on adjusted ones.
        @Test func johnsonKeepsSignedDistancesWhenReducedCostsNeedTheFullUnsignedRange() {
            let weight = CostDefinition<Network, Int8>.value { Int8($0) }
            let examples: [[(String, String, Int)]] = [
                [("a", "t", -128), ("s", "t", 127)],
                [("a", "s", -100), ("a", "t", -100), ("s", "t", 100)],
                [("s", "b", 60), ("b", "t", 40), ("a", "t", -60)],
            ]
            for edges in examples {
                let graph = Self.network(edges)
                let result = graph.shortestPathsForAllPairs(using: .johnson(weight: weight))
                let reference = graph.shortestPathsForAllPairs(using: .floydWarshall(weight: .value { $0 }))
                for source in graph.vertices() {
                    for target in graph.vertices() {
                        let expected = reference.distance(from: source, to: target)
                        let actual = result.distance(from: source, to: target)
                        if case .finite(let distance) = expected {
                            #expect(actual == .finite(Int8(distance)))
                            let path = result.path(from: source, to: target, in: graph)
                            #expect(path?.edges.reduce(0) { $0 + graph[$1] } == distance)
                        } else {
                            #expect(actual == .infinite)
                        }
                    }
                }
            }
        }

        @Test func johnsonAcceptsNegativeWeights() {
            let graph = Self.network([("a", "b", 5), ("b", "c", -4), ("a", "c", 2)])
            let distances = graph.shortestPathsForAllPairs(using: .johnson(weight: .value { $0 }))
            #expect(distances.distance(from: "a", to: "c") == .finite(1))
            #expect(graph.shortestPathsForAllPairs(using: .johnson(weight: .value { $0 })).path(from: "a", to: "c", in: graph)?.vertices == ["a", "b", "c"])
        }

        /// These weights are not exact in binary. Adjusting them in another order gives some a value just below zero.
        @Test func johnsonAdjustsRoundedWeightsWithoutGoingNegative() {
            var mismatches: [Int] = []
            var state: UInt64 = 9
            func random(below limit: UInt64) -> UInt64 {
                state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return (state >> 33) % limit
            }
            for round in 0 ..< 300 {
                // Every edge leads to a later vertex, so a negative weight never forms a negative cycle.
                var graph = KeyedGraph<Int, NoValue, Double>()
                for vertex in 0 ..< 8 { graph.addVertex(vertex) }
                for source in 0 ..< 8 {
                    for destination in (source + 1) ..< 9 where destination < 8 && random(below: 10) < 6 {
                        graph.addEdge(from: source, to: destination, value: Double(random(below: 90)) / 10 - 3)
                    }
                }
                let all = graph.shortestPathsForAllPairs(using: .johnson(weight: .value { $0 }))
                let reference = graph.shortestPaths(from: 0, using: .bellmanFord(weight: .value { $0 }))
                for vertex in 0 ..< 8 {
                    switch (all.distance(from: 0, to: vertex), reference.distance(to: vertex)) {
                        case (.infinite, .infinite): break
                        case (.finite(let actual), .finite(let expected)) where abs(actual - expected) < 1e-9: break
                        default: mismatches.append(round)
                    }
                }
            }
            #expect(mismatches.isEmpty)
        }

        #if compiler(>=6.2) && (os(macOS) || os(Linux))
            /// Distances to all vertices need every edge, so the search reads the negative weight.
            @Test func readingANegativeWeightStopsTheSearch() async {
                await #expect(processExitsWith: .failure) {
                    let graph = NonnegativeWeightTests.network([("a", "b", 5), ("b", "c", -4), ("a", "c", 2)])
                    _ = graph.shortestDistances(from: "a", using: .dijkstra(weight: .nonnegative(.value { $0 })))
                }
            }

            @Test func negativeValuesAreRefused() async {
                await #expect(processExitsWith: .failure) { _ = Nonnegative(-1) }
                await #expect(processExitsWith: .failure) { _ = Nonnegative(Double.nan) }
            }
        #endif
    }
#endif
