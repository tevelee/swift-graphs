#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    @testable import Graphs
    import Testing

    struct EdgeTourTests {
        /// Two squares that share a street. The two ends of that street have three streets each.
        private let blocks = WeightedGraph<String, UInt>(edges: [
            ("A", "B", 4), ("B", "C", 3), ("C", "D", 4), ("D", "A", 3), ("B", "E", 6), ("E", "F", 3), ("F", "C", 6),
        ])

        @Test func theCheapestStreetIsDrivenTwice() throws {
            let streets = blocks.undirected()
            let tour = try #require(streets.shortestTourOfEdges(startingAt: "A", weight: .value))
            #expect(tour.cost == 32)
            #expect(tour.path.source == "A")
            #expect(tour.path.destination == "A")
            #expect(tour.path.edges.count == 8)
            let repeated = tour.repeatedEdges.flatMap { [streets.source(of: $0), streets.destination(of: $0)] }
            #expect(repeated.compactMap { $0 }.sorted() == ["B", "C"])
            #expect(tour.isOptimal)
        }

        @Test func aRingNeedsNoRepetition() throws {
            let ring = WeightedGraph<Int, UInt>(edges: [(1, 2, 5), (2, 3, 5), (3, 1, 5)])
            let tour = try #require(ring.shortestTourOfEdges(weight: .value))
            #expect(tour.path.vertices == [1, 2, 3, 1])
            #expect(tour.repeatedEdges.isEmpty)
            #expect(try #require(ring.undirected().shortestTourOfEdges(weight: .value)).cost == 15)
        }

        @Test func aDeadEndIsDrivenBothWays() throws {
            let street = WeightedGraph<Int, UInt>(edges: [(1, 2, 5)])
            #expect(try #require(street.undirected().shortestTourOfEdges(weight: .value)).path.vertices == [1, 2, 1])
            // There is no way back on a one-way street.
            #expect(street.shortestTourOfEdges(weight: .value) == nil)
        }

        @Test func unreachableStreetsHaveNoTour() {
            let islands = WeightedGraph<Int, UInt>(vertices: [9], edges: [(1, 2, 1), (3, 4, 1)]).undirected()
            #expect(islands.shortestTourOfEdges(weight: .value) == nil)
            #expect(WeightedGraph<Int, UInt>(vertices: [9], edges: [(1, 2, 1)]).undirected().shortestTourOfEdges(startingAt: 9, weight: .value) == nil)
            #expect(WeightedGraph<Int, UInt>().shortestTourOfEdges(weight: .value) == nil)
        }

        @Test func withoutStreetsTheTourStaysAtItsStart() throws {
            let tour = try #require(WeightedGraph<Int, UInt>(vertices: [1, 2], edges: []).shortestTourOfEdges(startingAt: 2, weight: .value))
            #expect(tour.path.vertices == [2])
            #expect(tour.cost == 0)
        }

        /// The cheapest walk from the start and back over all edges, by trying every combination of place and covered edges.
        private func cheapestTour(_ edges: [(Int, Int, UInt)], isDirected: Bool) -> UInt? {
            let start = edges[0].0
            var costs = [[UInt?]](repeating: Array(repeating: nil, count: 1 << edges.count), count: 5)
            costs[start][0] = 0
            var hasChanged = true
            while hasChanged {
                hasChanged = false
                for (index, edge) in edges.enumerated() {
                    for (a, b) in isDirected ? [(edge.0, edge.1)] : [(edge.0, edge.1), (edge.1, edge.0)] {
                        for covered in costs[a].indices {
                            guard let cost = costs[a][covered].map({ $0 + edge.2 }) else { continue }
                            if let known = costs[b][covered | 1 << index], known <= cost { continue }
                            costs[b][covered | 1 << index] = cost
                            hasChanged = true
                        }
                    }
                }
            }
            return costs[start][(1 << edges.count) - 1]
        }

        private func check<G: IncidenceGraph>(_ tour: EdgeTour<Int, G.EdgeDescriptor, UInt>, in graph: G, edgeCount: Int, costs: (G.EdgeDescriptor) -> UInt)
        where G.VertexDescriptor == Int {
            let path = tour.path
            #expect(path.edges.map { graph.source(of: $0) } == Array(path.vertices.dropLast()))
            #expect(path.edges.map { graph.destination(of: $0) } == Array(path.vertices.dropFirst()))
            #expect(path.edges.count == edgeCount + tour.repeatedEdges.count)
            #expect(path.edges.reduce(0) { $0 + costs($1) } == tour.cost)
            #expect(path.vertices.first == path.vertices.last)
        }

        @Test func toursMatchAnExhaustiveSearch() throws {
            var solved = [0, 0]
            for round in 0 ..< 200 {
                // Few random one-way maps have a round trip, so every other one starts with a ring.
                let ring = round.isMultiple(of: 2) ? 2 + round / 2 % 4 : 0
                let places = 0 ..< (ring == 0 ? 5 : ring)
                var edges = (0 ..< ring).map { ($0, ($0 + 1) % ring, UInt.random(in: 0 ... 9)) }
                edges += (0 ..< 1 + round / 8 % 4).map { _ in (Int.random(in: places), Int.random(in: places), UInt.random(in: 0 ... 9)) }
                let graph = WeightedGraph<Int, UInt>(edges: edges)
                let start = edges[0].0

                let oneWay = graph.shortestTourOfEdges(startingAt: start, weight: .value)
                #expect(oneWay?.cost == cheapestTour(edges, isDirected: true), "\(edges)")
                if let oneWay {
                    check(oneWay, in: graph, edgeCount: edges.count) { graph[$0] }
                    #expect(Set(oneWay.path.edges) == Set(graph.edges()))
                    #expect(oneWay.isOptimal)
                    solved[0] += 1
                }

                let streets = graph.undirected()
                let bothWays = streets.shortestTourOfEdges(startingAt: start, weight: .value)
                #expect(bothWays?.cost == cheapestTour(edges, isDirected: false), "\(edges)")
                if let bothWays {
                    check(bothWays, in: streets, edgeCount: edges.count) { graph[streets.edgeIdentity(of: $0)] }
                    #expect(Set(bothWays.path.edges.map { streets.edgeIdentity(of: $0) }).count == edges.count)
                    #expect(bothWays.isOptimal)
                    solved[1] += 1
                }
            }
            #expect(solved[0] >= 100)
            #expect(solved[1] >= 100)
        }

        @Test func largeMapsAreCoveredCompletely() throws {
            let count = 120
            var edges = (0 ..< count).map { ($0, ($0 + 1) % count, UInt.random(in: 1 ... 30)) }
            edges += (0 ..< 150).map { _ in (Int.random(in: 0 ..< count), Int.random(in: 0 ..< count), UInt.random(in: 1 ... 30)) }
            let graph = WeightedGraph<Int, UInt>(edges: edges)
            let oneWay = try #require(graph.shortestTourOfEdges(weight: .value))
            #expect(oneWay.isOptimal)
            #expect(Set(oneWay.path.edges) == Set(graph.edges()))
            let streets = graph.undirected()
            let tour = try #require(streets.shortestTourOfEdges(weight: .value))
            check(tour, in: streets, edgeCount: edges.count) { graph[streets.edgeIdentity(of: $0)] }
            #expect(Set(tour.path.edges.map { streets.edgeIdentity(of: $0) }).count == edges.count)
            #expect(tour.cost <= edges.reduce(0) { $0 + $1.2 } * 2)
        }

        @Test func quickPairingsAreCloseToTheBest() {
            var (best, quick) = (0, 0)
            for _ in 0 ..< 60 {
                let points = (0 ..< 16).map { _ in (Int.random(in: 0 ..< 1000), Int.random(in: 0 ..< 1000)) }
                let pairing = VertexPairing(costs: points.map { a in points.map { abs(a.0 - $0.0) + abs(a.1 - $0.1) } })
                let (exact, approximate) = (pairing.exact(Array(0 ..< 16)), pairing.approximate())
                #expect(Set(approximate.flatMap { [$0.0, $0.1] }).count == 16)
                #expect(pairing.cost(of: approximate) >= pairing.cost(of: exact))
                best += pairing.cost(of: exact)
                quick += pairing.cost(of: approximate)
            }
            #expect(Double(quick) < Double(best) * 1.05)
        }

        @Test func aCancelledTaskGetsNoTour() async {
            let blocks = blocks
            let isCancelled = await Task { () -> Bool in
                withUnsafeCurrentTask { $0?.cancel() }
                return (try? blocks.withTaskCancellation { $0.shortestTourOfEdges(weight: .value)?.cost }) == nil
            }.value
            #expect(isCancelled)
        }
    }
#endif
