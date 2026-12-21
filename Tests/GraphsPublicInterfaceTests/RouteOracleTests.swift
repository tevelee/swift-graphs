#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    // Enumerate simple routes on the input triples, independently of the library's
    // traversal, relaxation, landmark and predecessor implementations.
    @Test func compareTradeOffsAndCertificatesWithSimpleRoutes() {
        typealias Network = WeightedGraph<Int, UInt>
        for seed in 0 ..< 384 {
            var random = UInt64(seed)
            func draw(_ modulus: UInt64) -> UInt {
                random = random &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return UInt((random >> 32) % modulus)
            }
            let edges = (0 ..< 13).map { _ in (Int(draw(5)), Int(draw(5)), draw(7)) }
            let graph = Network(vertices: [0, 1, 2, 3, 4]) { for edge in edges { edge } }
            let fare = CostDefinition<Network, UInt>.edge { (graph[$0] + 4) % 7 }
            var totals = Set<[UInt]>()
            func enumerate(_ node: Int, _ seen: Set<Int>, _ minutes: UInt, _ money: UInt) {
                if node == 4 {
                    totals.insert([minutes, money])
                    return
                }
                for (a, b, w) in edges where a == node && !seen.contains(b) {
                    enumerate(b, seen.union([b]), minutes + w, money + (w + 4) % 7)
                }
            }
            enumerate(0, [0], 0, 0)
            let expected = totals.filter { pair in
                !totals.contains { $0 != pair && $0[0] <= pair[0] && $0[1] <= pair[1] }
            }.sorted { $0.lexicographicallyPrecedes($1) }
            let actual = graph.paretoPaths(from: 0, to: 4, using: .multiObjectiveDijkstra(minimizing: .value, fare))
            #expect(actual.map(\.costs) == expected, "seed \(seed)")
            let exact = expected.first?.first
            let h = graph.landmarks([1, 2], weight: .value).heuristic(to: 4)
            #expect(graph.shortestDistance(from: 0, to: 4, using: .aStar(weight: .value, heuristic: h)) == exact, "seed \(seed)")
            let automatic = graph.landmarks(count: 2, weight: .value).heuristic(to: 4)
            let contour = graph.shortestPath(from: 0, to: 4, using: .idaStar(weight: .value, heuristic: automatic))
            #expect(contour?.edges.reduce(UInt.zero) { $0 + graph[$1] } == exact, "seed \(seed)")
            let timetable = graph.earliestArrival(
                from: 0,
                to: 4,
                using: .timeDependentDijkstra(departingAt: UInt(7), arrival: { edge, time in time + graph[edge] })
            )
            #expect(timetable?.time == exact.map { $0 + 7 }, "seed \(seed)")
            let repairing = Array(graph.pathSolutions(from: 0, to: 4, using: .araStar(weight: .value, heuristic: automatic, initialInflation: 5)))
            let immediate = Array(graph.pathSolutions(from: 0, to: 4, using: .anytimeAStar(weight: .value, heuristic: h, initialInflation: 5)))
            for results in [repairing, immediate] {
                #expect(results.last?.cost == exact, "seed \(seed)")
                guard let exact else { continue }
                #expect(results.last?.isOptimal == true, "seed \(seed)")
                for result in results {
                    #expect(result.cost <= UInt(result.bound) * exact, "seed \(seed)")
                    #expect(result.cost == result.path.edges.reduce(UInt(0)) { $0 + graph[$1] }, "seed \(seed)")
                }
                for (first, second) in zip(results, results.dropFirst()) {
                    #expect(first.cost > second.cost || (second.isOptimal && first.cost == second.cost), "seed \(seed)")
                }
            }
        }
    }

    @Test func boundedSchedulesMatchAllJointMoves() {
        let links = [(0, 1), (0, 2), (1, 0), (1, 2), (2, 0), (2, 1)]
        for mask in 0 ..< 64 {
            let edges = links.enumerated().compactMap { mask & (1 << $0.offset) == 0 ? nil : $0.element }
            let graph = InlineGraph(edges: edges)
            func moves(_ v: Int) -> [Int] {
                [v] + edges.compactMap { $0.0 == v ? $0.1 : nil }
            }
            var best: Int?
            // Each non-goal position at time t requires final arrival at t+1 or later.
            func visit(_ a: Int, _ b: Int, _ t: Int, _ first: Int, _ second: Int) {
                if a == 1 && b == 0 {
                    best = min(best ?? Int.max, first + second)
                    return
                }
                if t == 3 { return }
                for x in moves(a) {
                    for y in moves(b) where x != y && !(x == b && y == a) {
                        visit(x, y, t + 1, a == 1 ? first : t + 1, b == 0 ? second : t + 1)
                    }
                }
            }
            visit(0, 1, 0, 0, 0)
            let routes = graph.agentSchedules(for: [(0, 1), (1, 0)], using: .conflictBasedSearch(maximumSteps: 3))
            // Swift 6.0 intermittently exceeds its type-checking limit when #expect contains this sum.
            let total = routes?.reduce(0) { (sum: Int, route: [Int]) in sum + route.count - 1 }
            #expect(total == best, "mask \(mask)")
        }
    }
#endif
