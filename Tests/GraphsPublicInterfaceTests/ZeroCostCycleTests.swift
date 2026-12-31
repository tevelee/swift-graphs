#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct ZeroCostCycleTests {
        typealias Roads = WeightedGraph<Int, Double>
        typealias Route = GraphPath<Int, KeyedEdge<Int>>

        enum Method: CaseIterable, Sendable {
            case bellmanFord, spfa, johnson, floydWarshall
        }

        private static func routes(from source: Int, in graph: Roads, using method: Method) -> (Int) -> (path: Route, distance: Cost<Double>?)? {
            func row(_ row: SingleSourceShortestPaths<Int, KeyedEdge<Int>, Double>) -> (Int) -> (Route, Cost<Double>?)? {
                { stop in row.path(to: stop, in: graph).map { ($0, row.distance(to: stop)) } }
            }
            func table(_ table: AllPairsShortestPaths<Int, KeyedEdge<Int>, Double>) -> (Int) -> (Route, Cost<Double>?)? {
                { stop in table.path(from: source, to: stop, in: graph).map { ($0, table.distance(from: source, to: stop)) } }
            }
            return switch method {
                case .bellmanFord: row(graph.shortestPaths(from: source, using: .bellmanFord(weight: .value)))
                case .spfa: row(graph.shortestPaths(from: source, using: .spfa(weight: .value)))
                case .johnson: table(graph.shortestPathsForAllPairs(using: .johnson(weight: .value)))
                case .floydWarshall: table(graph.shortestPathsForAllPairs(using: .floydWarshall(weight: .value)))
            }
        }

        // Each road climbs in one direction and descends by the same amount in the other.
        // Going out and back costs exactly zero, although 2.4 + 2.7 − 2.7 rounds to less than 2.4.
        private static func twoWay(_ roads: [(Int, Int, Double)]) -> Roads {
            Roads(edges: roads.flatMap { [($0.0, $0.1, $0.2), ($0.1, $0.0, -$0.2)] })
        }

        // Without loops, one route leads to each stop.
        private static func branchingRoads(stops: Int, spread: Int) -> [(Int, Int, Double)] {
            (1 ..< stops).map { stop in
                let distance = 1 + (stop * 13) % spread
                let tenths = (stop * 37) % 61 - 30
                return (max(0, stop - distance), stop, Double(tenths) / 10)
            }
        }

        @Test(arguments: Method.allCases)
        func goingOutAndBackIsNotANegativeCycle(_ method: Method) throws {
            let graph = Self.twoWay([(0, 1, 2.4), (1, 2, 2.7)])
            let route = try #require(Self.routes(from: 0, in: graph, using: method)(2))
            #expect(route.path.vertices == [0, 1, 2])
            #expect(route.distance == .finite(2.4 + 2.7))
        }

        @Test(arguments: Method.allCases)
        func everyStopOfATwoWayNetworkIsReached(_ method: Method) throws {
            for (count, spread) in [(4, 3), (12, 5), (40, 7), (90, 1)] {
                let roads = Self.branchingRoads(stops: count, spread: spread)
                let route = Self.routes(from: 0, in: Self.twoWay(roads), using: method)
                var expected: [(vertices: [Int], distance: Double)] = [([0], 0)]
                for (parent, stop, climb) in roads {
                    let previous = expected[parent]
                    expected.append((previous.vertices + [stop], previous.distance + climb))
                    let found = try #require(route(stop), "\(count) stops, no route to \(stop)")
                    #expect(found.path.vertices == expected[stop].vertices)
                    #expect(found.distance == .finite(expected[stop].distance))
                }
            }
        }

        @Test(arguments: Method.allCases)
        func aRoundedGainIsNotANegativeCycle(_ method: Method) throws {
            // Going round costs 0.25. After a long first leg, it seems to save 1.
            let prefix = Double(1 << 53)
            let graph = Roads(edges: [(0, 1, prefix), (1, 2, 1), (2, 1, -0.75), (1, 3, 0)])
            let route = Self.routes(from: 0, in: graph, using: method)
            for (stop, vertices) in [(1, [0, 1]), (2, [0, 1, 2]), (3, [0, 1, 3])] {
                let found = try #require(route(stop))
                #expect(found.path.vertices == vertices)
                #expect(found.distance == .finite(prefix))
            }
        }

        @Test(arguments: Method.allCases)
        func aFiniteCycleCanOverflowHalfwayRound(_ method: Method) throws {
            let large = Double.greatestFiniteMagnitude
            // The first two edges add to -infinity in Double. The return edges cancel both.
            let graph = Roads(edges: [(0, 1, -large), (1, 2, -large), (2, 3, large), (3, 0, large)])
            let routes = Self.routes(from: 0, in: graph, using: method)
            #expect(routes(0)?.distance == .finite(0))
            #expect(routes(1)?.distance == .finite(-large))
            #expect(routes(2)?.path.vertices == [0, 1, 2])
        }

        @Test(arguments: Method.allCases)
        func aNegativeCycleStillCountsAfterOverflow(_ method: Method) {
            let large = Double.greatestFiniteMagnitude
            let graph = Roads(edges: [(0, 1, -large), (1, 2, -large), (2, 3, large), (3, 0, large.nextDown)])
            #expect(Self.routes(from: 0, in: graph, using: method)(1) == nil)
        }

        @Test(arguments: [0x1p55, -0x1p55])
        func roundingCanHideANegativeCycle(prefix: Double) {
            // In travel order, adding -2 and then 1 leaves the rounded distance unchanged.
            let graph = Roads(edges: [(0, 1, prefix), (1, 2, -2), (2, 1, 1), (3, 3, 0)])
            var reports = 0
            let slow = graph.shortestPaths(
                from: 0,
                using: .bellmanFord(weight: .value).observing { if case .negativeCycleDetected = $0 { reports += 1 } }
            )
            let fast = graph.shortestPaths(
                from: 0,
                using: .spfa(weight: .value).observing { if case .negativeCycleDetected = $0 { reports += 1 } }
            )
            #expect(slow.status == .negativeCycle)
            #expect(fast.status == .negativeCycle)
            #expect(reports == 2)
            #expect(graph.shortestPaths(from: 3, using: .bellmanFord(weight: .value)).status == .complete)
            #expect(graph.shortestPaths(from: 3, using: .spfa(weight: .value)).status == .complete)
        }

        @Test func aRoundedTieKeepsTheOriginalRouteWithoutACycle() throws {
            let graph = Roads(edges: [(0, 1, 0x1p55), (0, 2, 0x1p55), (1, 2, -1)])
            for method in [Method.bellmanFord, .spfa] {
                let route = try #require(Self.routes(from: 0, in: graph, using: method)(2))
                #expect(route.path.vertices == [0, 2])
            }
        }

        @Test func smallNegativeCyclesAreStillReported() {
            for size in [2, 3, 20] {
                for gain in [0.1, 1e-9] {
                    var edges = (1 ..< size).map { ($0 - 1, $0, 2.7) }
                    edges.append((size - 1, 0, -2.7 * Double(size - 1) - gain))
                    let graph = Roads(edges: edges)
                    var reported = 0
                    let slow = graph.shortestPaths(
                        from: 0,
                        using: .bellmanFord(weight: .value).observing { if case .negativeCycleDetected = $0 { reported += 1 } }
                    )
                    #expect(slow.hasNegativeCycle && slow.path(to: size - 1, in: graph) == nil)
                    let fast = graph.shortestPaths(
                        from: 0,
                        using: .spfa(weight: .value).observing { if case .negativeCycleDetected = $0 { reported += 1 } }
                    )
                    #expect(fast.hasNegativeCycle && fast.path(to: size - 1, in: graph) == nil)
                    let sparse = graph.shortestPathsForAllPairs(
                        using: .johnson(weight: .value).observing { if case .negativeCycleDetected = $0 { reported += 1 } }
                    )
                    #expect(sparse.distances.isEmpty)
                    #expect(graph.shortestPathsForAllPairs(using: .floydWarshall(weight: .value)).distances.isEmpty)
                    #expect(reported == 3)
                }
            }
        }

        @Test func eventsEndWithTheRoutesThatAreReturned() {
            let graph = Self.twoWay([(0, 1, 2.4), (1, 2, 2.7), (2, 3, -0.4), (1, 4, 0.9)])
            var slow: [Int: Double] = [:]
            let first = graph.shortestPaths(
                from: 0,
                using: .bellmanFord(weight: .value).observing { event in
                    switch event {
                        case .edgeRelaxed(let relaxation): slow[relaxation.edge.destination] = relaxation.newCost
                        case .negativeCycleDetected: Issue.record("No cycle has a negative cost")
                        default: break
                    }
                }
            )
            var fast: [Int: Double] = [:]
            let second = graph.shortestPaths(
                from: 0,
                using: .spfa(weight: .value).observing { event in
                    switch event {
                        case .edgeRelaxed(let relaxation): fast[relaxation.edge.destination] = relaxation.newCost
                        case .negativeCycleDetected: Issue.record("No cycle has a negative cost")
                        default: break
                    }
                }
            )
            for stop in 1 ... 4 {
                #expect(slow[stop].map(Cost.finite) == first.distance(to: stop))
                #expect(fast[stop].map(Cost.finite) == second.distance(to: stop))
            }
        }

        @Test func reducedCostsAreNotNegative() {
            let graph = Self.twoWay(Self.branchingRoads(stops: 12, spread: 5))
            var reduced: [Double] = []
            _ = graph.shortestPathsForAllPairs(
                using: .johnson(weight: .value).observing { if case .edgeReweighted(let value) = $0 { reduced.append(value.weight) } }
            )
            #expect(reduced.count == 22)
            #expect(reduced.allSatisfy { $0 >= 0 })
        }

        // A graph whose rows can be read once.
        private final class Stream: VertexListGraph, IncidenceGraph {
            let edges: [(source: Int, destination: Int)]
            var reads: [Int: Int] = [:]
            init(_ edges: [(source: Int, destination: Int)]) { self.edges = edges }

            func vertices() -> Range<Int> { 0 ..< 5 }
            func outgoingEdges(of vertex: Int) -> [Int] {
                reads[vertex, default: 0] += 1
                return reads[vertex] == 1 ? edges.indices.filter { edges[$0].source == vertex } : []
            }
            func source(of edge: Int) -> Int? { edges[edge].source }
            func destination(of edge: Int) -> Int? { edges[edge].destination }
        }

        @Test func roundedLabelsOnADAGDoNotReadSPFACostsAgain() {
            // Every indirect offer ties the direct edge after rounding. No edge can close a cycle.
            let graph = Stream([(0, 1), (0, 2), (0, 3), (0, 4), (1, 2), (2, 3), (3, 4)])
            var reads: [Int] = []
            let row = graph.shortestPaths(
                from: 0,
                using: .spfa(
                    weight: .edge { edge in
                        reads.append(edge)
                        return edge < 4 ? 0x1p55 : -1.0
                    }
                )
            )
            #expect(row.status == .complete)
            #expect(row.distance(to: 4) == .finite(0x1p55))
            #expect(reads == Array(graph.edges.indices))
            #expect(graph.reads == [0: 1, 1: 1, 2: 1, 3: 1, 4: 1])
        }

        @Test func aStrictlyWorseRoundedOfferDoesNotStartAnExactSearch() {
            // 0.1 + 0.2 rounds up, but even its exact sum exceeds the direct cost of 0.25.
            let graph = Stream([(0, 1), (0, 2), (1, 2), (2, 1)])
            let costs = [0.1, 0.25, 0.2, -0.125]
            var reads: [Int] = []
            let row = graph.shortestPaths(
                from: 0,
                using: .spfa(
                    weight: .edge { edge in
                        reads.append(edge)
                        return costs[edge]
                    }
                )
            )
            #expect(row.status == .complete)
            #expect(row.distance(to: 2) == .finite(0.25))
            #expect(reads == Array(graph.edges.indices))
        }

        @Test func spfaReadsEachRowOnce() {
            let climbs = [2.4, -2.4, 2.7, -2.7, -0.4, 0.4, 0.9, -0.9]
            let graph = Stream([(0, 1), (1, 0), (1, 2), (2, 1), (2, 3), (3, 2), (1, 4), (4, 1)])
            let row = graph.shortestPaths(from: 0, using: .spfa(weight: .edge { climbs[$0] }))
            #expect(!row.hasNegativeCycle)
            #expect(row.path(to: 3, in: graph)?.vertices == [0, 1, 2, 3])
            #expect(graph.reads == [0: 1, 1: 1, 2: 1, 3: 1, 4: 1])
        }

        @Test func cancellingAnyStepLeavesAnIncompleteResult() async {
            let climbs = [2.4, -2.4, 2.7, -2.7, -0.4, 0.4]
            let graph = InlineGraph(edges: [(0, 1), (1, 0), (1, 2), (2, 1), (2, 3), (3, 2)])
            func search(_ graph: some IncidenceGraph<Int, SimpleEdge<Int>> & VertexListGraph & EdgeListGraph, slowly: Bool, step: @escaping () -> Void) -> Bool
            {
                func cost(_ edge: SimpleEdge<Int>) -> Double {
                    step()
                    return (edge.source < edge.destination ? 1 : -1) * climbs[2 * min(edge.source, edge.destination)]
                }
                let row =
                    slowly
                    ? graph.shortestPaths(from: 0, using: .bellmanFord(weight: .edge(cost)).observing { _ in step() })
                    : graph.shortestPaths(from: 0, using: .spfa(weight: .edge(cost)).observing { _ in step() })
                return row.isComplete && row.path(to: 3, in: graph)?.vertices == [0, 1, 2, 3]
            }
            for slowly in [false, true] {
                var count = 0
                #expect(search(graph, slowly: slowly) { count += 1 })
                for stop in 1 ... count {
                    await Task {
                        var steps = 0
                        let result = try? graph.withTaskCancellation { view in
                            search(view, slowly: slowly) {
                                steps += 1
                                if steps == stop { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                        }
                        #expect(result == nil)
                        #expect(steps == stop, "cancelled at step \(stop)")
                    }.value
                }
            }
        }
    }
#endif
