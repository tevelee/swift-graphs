import Graphs
import Testing

// Strategies called without `weight:` or `capacity:` read each edge's stored value. Signed values are marked
// `.nonnegative(.value)` for Dijkstra's family, and every answer matches the explicit call.

// Type-check the same generic clients against the unavailable declarations.
#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    @available(*, unavailable)
#endif
struct StoredValueWeightTests {
    private func searches<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(_ streets: G)
    where G.VertexDescriptor == String, G.Payload == UInt {
        let minutes = streets.shortestDistances(from: "A", using: .dijkstra(weight: .nonnegative(.value)))
        #expect(streets.shortestDistances(from: "A", using: .dijkstra()) == minutes)
        #expect(streets.shortestDistances(from: "A", using: .uniformCostSearch()) == minutes)
        #expect(streets.shortestDistance(from: "A", to: "D", using: .dijkstra()) == 4)

        let goal = { (vertex: String) in vertex == "D" }
        let route = streets.shortestPath(from: "A", until: goal, using: .dijkstra())?.vertices
        #expect(route == ["A", "C", "B", "D"])
        #expect(streets.shortestPath(from: "A", until: goal, using: .uniformCostSearch())?.vertices == route)
        #expect(streets.shortestPath(from: "A", until: goal, using: .aStar(heuristic: .uniform(0)))?.vertices == route)
        let total = streets.shortestPath(from: "A", until: goal, using: .aStar(heuristic: .uniform(UInt.zero), calculateTotalCost: +))
        #expect(total?.vertices == route)
        #expect(streets.allShortestPaths(from: "A", until: goal, using: .backtrackingDijkstra()).map(\.vertices) == [route])
        #expect(streets.allShortestPaths(from: "A", until: goal, using: .dijkstra().recordingAllPredecessors()).map(\.vertices) == [route])

        let visits = Array(streets.search(from: "A", using: .dijkstra()).map(\.currentVertex))
        #expect(visits == streets.search(from: "A", using: .dijkstra(weight: .nonnegative(.value))).map(\.currentVertex))
        #expect(streets.search(from: "A", using: .dijkstra().withinCost(1)).map(\.currentVertex) == ["A", "C"])

        let dijkstra = streets.search(fromAnyOf: ["A", "B"], using: .dijkstra())
        let uniform = streets.search(fromAnyOf: ["A", "B"], using: .uniformCostSearch())
        #expect(dijkstra.first { $0.currentVertex == "D" }?.settledDistance == 1)
        #expect(uniform.first { $0.currentVertex == "D" }?.settledDistance == 1)

        let row = streets.shortestPaths(from: "A", using: .dijkstra())
        #expect(row.distance(to: "D") == .finite(4))
        #expect(streets.shortestPaths(from: "A", using: .uniformCostSearch()).distance(to: "B") == .finite(UInt(3)))
        #expect(streets.shortestPathsForAllPairs(using: .dijkstra().allPairs()).distance(from: "A", to: "D") == row.distance(to: "D"))
    }

    private func unsigned<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(_ graph: G)
    where G.VertexDescriptor == Int, G.Payload == UInt {
        let explicit: [Int: UInt] = graph.shortestDistances(from: 0, using: .dijkstra(weight: .value))
        let inferred: [Int: UInt] = graph.shortestDistances(from: 0, using: .dijkstra())
        #expect(inferred == explicit)
        #expect(inferred == [0: 0, 1: 1, 2: 2])
    }

    private func bounded<G: IncidenceGraph & EdgeValuedGraph>(_ graph: G)
    where G.VertexDescriptor == Int, G.Payload: BinaryInteger {
        let goal = { (vertex: Int) in vertex == 2 }
        let buckets = graph.shortestPath(from: 0, until: goal, using: .dial(maximumEdgeWeight: 1))
        #expect(buckets?.vertices == [0, 1, 2])
        #expect(graph.shortestPath(from: 0, until: goal, using: .zeroOneBFS())?.vertices == buckets?.vertices)
        #expect(graph.shortestDistance(from: 0, to: 2, using: .zeroOneBFS()) == 1)

        let dial = graph.search(fromAnyOf: [0, 3], using: .dial(maximumEdgeWeight: 1))
        let binary = graph.search(fromAnyOf: [0, 3], using: .zeroOneBFS())
        #expect(dial.first { $0.currentVertex == 1 }?.settledDistance == 0)
        #expect(binary.first { $0.currentVertex == 1 }?.settledDistance == 0)
        #expect(graph.shortestDistance(from: 0, to: 2, using: .dijkstra(weight: .nonnegative(.value))) == 1)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        private static let streets = WeightedGraph<String, UInt> {
            ("A", "B", 4)
            ("A", "C", 1)
            ("C", "B", 2)
            ("B", "D", 1)
            ("C", "D", 5)
        }

        @Test func validatedWeightsPreserveTheirDistanceType() throws {
            #expect(Nonnegative(exactly: -1) == nil)
            #expect(Nonnegative(exactly: Double.nan) == nil)
            #expect(Nonnegative(exactly: 0)?.value == 0)
            let weight = try #require(Nonnegative(exactly: 3))
            let graph = WeightedGraph(edges: [(0, 1, weight), (1, 2, weight)])
            let distance: Int? = graph.shortestDistance(from: 0, to: 2, using: .dijkstra())
            #expect(distance == 6)
            #expect(graph.shortestPath(from: 0, to: 2, using: .aStar(heuristic: .uniform(0)))?.vertices == [0, 1, 2])
        }

        @Test func searchStrategiesReadTheStoredValue() {
            searches(Self.streets)
            unsigned(
                WeightedGraph<Int, UInt> {
                    (0, 1, 1)
                    (1, 2, 1)
                }
            )
            bounded(
                WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3]) {
                    (0, 1, 0)
                    (1, 2, 1)
                }
            )
        }

        @Test func storedBinaryCostsWorkWithUnsignedEdges() {
            let graph = WeightedGraph<Int, UInt>(vertices: [3]) {
                (0, 1, 0)
                (1, 2, 1)
            }
            bounded(graph)
            let row: [Int: Int] = graph.shortestDistances(from: 0, using: .zeroOneBFS())
            #expect(row == [0: 0, 1: 0, 2: 1])
            let paths = graph.shortestPaths(from: 0, using: .zeroOneBFS().recordingAllPredecessors())
            #expect(paths.path(to: 2, in: graph)?.vertices == [0, 1, 2])
        }

        @Test func storedCostsCanBeNarrowerThanTheirSum() {
            let graph = WeightedGraph<Int, UInt8> {
                (0, 1, 255)
                (1, 2, 1)
            }
            let distance: Int? = graph.shortestDistance(from: 0, to: 2, using: .dial(maximumEdgeWeight: 255))
            #expect(distance == 256)
            let rows = graph.shortestPathsForAllPairs(using: .dial(maximumEdgeWeight: 255).allPairs())
            #expect(rows.distance(from: 0, to: 2) == .finite(256))
        }

        @Test func pathStrategiesReadTheStoredValue() {
            let streets = Self.streets
            let route = streets.shortestPath(from: "A", to: "D", using: .dijkstra())?.vertices
            #expect(route == ["A", "C", "B", "D"])
            #expect(streets.shortestPath(from: "A", to: "D", using: .bidirectionalDijkstra())?.vertices == route)
            #expect(streets.shortestPath(from: "A", to: "D", using: .idaStar(heuristic: .uniform(0)))?.vertices == route)
            #expect(streets.shortestPath(from: "A", to: "D", using: .bellmanFord())?.vertices == route)
            #expect(streets.shortestPath(from: "A", to: "D", using: .spfa())?.vertices == route)
            let widest = streets.shortestPath(from: "A", to: "D", using: .widest(weight: .value))?.vertices
            #expect(streets.shortestPath(from: "A", to: "D", using: .widest())?.vertices == widest)
            #expect(streets.shortestPath(from: "A", to: "D", using: .minimax())?.vertices == route)

            let alternatives = streets.kShortestPaths(from: "A", to: "D", k: 3, using: .yen()).map(\.vertices)
            let explicit = streets.kShortestPaths(from: "A", to: "D", k: 3, using: .yen(weight: .nonnegative(.value))).map(\.vertices)
            #expect(alternatives == explicit)
            #expect(alternatives.first == route)
        }

        @Test func allPairsStrategiesReadTheStoredValue() {
            let streets = Self.streets
            #expect(streets.shortestPathsForAllPairs(using: .floydWarshall()).distance(from: "A", to: "D") == .finite(UInt(4)))
            #expect(streets.shortestPathsForAllPairs(using: .johnson()).distance(from: "C", to: "D") == .finite(UInt(3)))
            #expect(streets.shortestPathsForAllPairs(using: .bellmanFord().allPairs()).distance(from: "A", to: "B") == .finite(UInt(3)))
        }

        @Test func negativeValuesReachStrategiesThatAcceptThem() {
            let ledger = WeightedGraph<String, Int> {
                ("A", "B", 4)
                ("A", "C", 5)
                ("C", "B", -3)
            }
            #expect(ledger.shortestDistances(from: "A", using: .bellmanFord()) == ["A": 0, "B": 2, "C": 5])
            #expect(ledger.shortestDistances(from: "A", using: .spfa()) == ["A": 0, "B": 2, "C": 5])
            #expect(ledger.shortestPathsForAllPairs(using: .johnson()).distance(from: "A", to: "B") == .finite(2))
        }
    #endif
}

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Test func acyclicPathsReadTheStoredValue() {
        let tasks = WeightedGraph<String, Int> {
            ("A", "B", 4)
            ("A", "C", 1)
            ("C", "B", 2)
            ("B", "D", 1)
        }
        #expect(tasks.shortestPath(from: "A", to: "D", using: .dag())?.vertices == ["A", "C", "B", "D"])
        #expect(tasks.longestPath(from: "A", to: "D", using: .dag())?.vertices == ["A", "B", "D"])
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    @Test func planningStrategiesReadTheStoredValue() {
        let streets = WeightedGraph<String, UInt> {
            ("A", "B", 4)
            ("A", "C", 1)
            ("C", "B", 2)
            ("B", "D", 1)
            ("C", "D", 5)
        }
        let route = ["A", "C", "B", "D"]
        let lifelong = streets.planner(from: "A", to: "D", using: .lpaStar())
        #expect(lifelong.path()?.vertices == route)
        #expect(lifelong.distance() == 4)
        let moving = streets.planner(from: "A", to: "D", using: .dStarLite())
        #expect(moving.path()?.vertices == route)
        #expect(moving.distance() == 4)
        let blocks = WeightedGraph<String, UInt> {
            ("A", "B", 4)
            ("A", "C", 1)
            ("C", "B", 2)
            ("B", "D", 1)
            ("C", "D", 5)
        }
        #expect(blocks.pathSolutions(from: "A", to: "D", using: .anytimeAStar(heuristic: .uniform(0))).map(\.cost).last == UInt(4))
        #expect(blocks.pathSolutions(from: "A", to: "D", using: .araStar(heuristic: .uniform(0))).map(\.cost).last == UInt(4))
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @Test func spanningTreesReadTheStoredValue() {
        let roads = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (0, 2, 4)
            (1, 2, 2)
            (2, 3, 3)
        }.undirected()
        let explicit = roads.minimumSpanningForest(using: .kruskal(weight: .value)).edges()
        #expect(roads.minimumSpanningForest(using: .kruskal()).edges() == explicit)
        #expect(roads.minimumSpanningForest(using: .prim()).edges().count == explicit.count)
        #expect(roads.minimumSpanningForest(using: .boruvka()).edges().count == explicit.count)
        #expect(Array(roads.spanningTreeEdges(using: .prim().startingAt(3))).count == 3)
        #expect(roads.minimumCut(using: .stoerWagner())?.cutWeight == roads.minimumCut(using: .stoerWagner(weight: .value))?.cutWeight)
    }

    @Test func flowStrategiesCanIgnoreStoredLabels() {
        let routes = WeightedGraph<Int, String> {
            (0, 1, "local")
            (1, 2, "express")
            (0, 2, "direct")
        }
        #expect(routes.maximumFlow(from: 0, to: 2, using: .dinic(capacity: .unit)).flowValue == 2)
        #expect(routes.maximumFlow(from: 0, to: 2, using: .edmondsKarp(capacity: .unit)).flowValue == 2)
        #expect(routes.maximumFlow(from: 0, to: 2, using: .fordFulkerson(capacity: .unit)).flowValue == 2)
    }

    @Test func flowStrategiesReadTheStoredCapacity() {
        let pipes = WeightedGraph<String, Int> {
            ("s", "a", 3)
            ("s", "b", 2)
            ("a", "b", 1)
            ("a", "t", 2)
            ("b", "t", 3)
        }
        #expect(pipes.maximumFlow(from: "s", to: "t", using: .dinic()).flowValue == 5)
        #expect(pipes.maximumFlow(from: "s", to: "t", using: .edmondsKarp()).flowValue == 5)
        #expect(pipes.maximumFlow(from: "s", to: "t", using: .fordFulkerson()).flowValue == 5)
    }
#endif
