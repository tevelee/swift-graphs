import Graphs
import Testing

struct StopRouteTests {
    /// The letters lie on a line, so any other order walks back and forth.
    private let street = InlineGraph(edges: [("A", "B"), ("B", "C"), ("C", "D"), ("D", "E")].flatMap { [($0.0, $0.1), ($0.1, $0.0)] })

    @Test func stopsAreVisitedInTheBestOrder() throws {
        let route = try #require(street.shortestRoute(from: "A", to: "E", visiting: ["D", "B", "C"]))
        #expect(route.stops == ["A", "B", "C", "D", "E"])
        #expect(route.path.vertices == ["A", "B", "C", "D", "E"])
        #expect(route.cost == 4)
        #expect(route.isOptimal)
    }

    @Test func theRouteCanReturnToItsStart() throws {
        let route = try #require(street.shortestRoute(from: "C", to: "C", visiting: ["E", "B"]))
        #expect(route.cost == 6)
        #expect(route.stops.first == "C" && route.stops.last == "C")
        #expect(route.path.source == "C" && route.path.destination == "C")
        #expect(route.path.vertices.count == 7)
    }

    @Test func theRouteCanEndAtAnyStop() throws {
        let route = try #require(street.shortestRoute(from: "B", visiting: ["E", "A"]))
        #expect(route.stops == ["B", "A", "E"])
        #expect(route.cost == 5)
        #expect(route.path.destination == "E")
    }

    @Test func repeatedStopsAndEndpointsCountOnce() throws {
        let route = try #require(street.shortestRoute(from: "A", to: "C", visiting: ["B", "A", "B", "C"]))
        #expect(route.stops == ["A", "B", "C"])
        #expect(route.cost == 2)
    }

    @Test func withoutStopsTheRouteIsAShortestPath() throws {
        let route = try #require(street.shortestRoute(from: "A", to: "D", visiting: []))
        #expect(route.path == street.shortestPath(from: "A", to: "D"))
        #expect(route.stops == ["A", "D"])
        let stay = try #require(street.shortestRoute(from: "A", visiting: ["A"]))
        #expect(stay.stops == ["A"])
        #expect(stay.path.edges.isEmpty)
        #expect(stay.cost == 0)
    }

    @Test func thereMayBeNoRoute() {
        let oneWay = InlineGraph(edges: [("A", "B"), ("A", "C"), ("B", "D"), ("C", "D")])
        #expect(oneWay.shortestRoute(from: "A", to: "D", visiting: ["B", "C"]) == nil)
        #expect(oneWay.shortestRoute(from: "A", to: "D", visiting: ["B", "C"], using: .localSearch) == nil)
        #expect(oneWay.shortestRoute(from: "A", to: "A", visiting: ["B"]) == nil)
        #expect(oneWay.shortestRoute(from: "D", visiting: ["A"]) == nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func aCheaperDetourBeatsTheDirectRoad() throws {
            let roads = WeightedGraph<String, UInt>(edges: [
                ("Depot", "North", 9), ("Depot", "East", 2), ("East", "North", 3), ("North", "Depot", 4), ("East", "Depot", 2), ("North", "East", 3),
            ])
            let route = try #require(roads.shortestRoute(from: "Depot", to: "Depot", visiting: ["North", "East"], weight: .value))
            #expect(route.stops == ["Depot", "East", "North", "Depot"])
            #expect(route.cost == 9)
            #expect(route.path.edges.map { roads[$0] } == [2, 3, 4])
        }

        private struct Example {
            var graph: WeightedGraph<Int, UInt>
            var end: Int?
            var stops: [Int]
        }

        private func randomExample(stops: Int, vertices: Int, edges: Int) -> Example {
            let pairs = (0 ..< edges).map { _ in
                (Int.random(in: 0 ..< vertices), Int.random(in: 0 ..< vertices), UInt.random(in: 0 ... 20))
            }
            return Example(
                graph: WeightedGraph(vertices: Array(0 ..< vertices), edges: pairs),
                end: [nil, 0, 1].randomElement()!,
                stops: Array((2 ..< vertices).shuffled().prefix(stops))
            )
        }

        private func permutations(_ items: [Int]) -> [[Int]] {
            guard !items.isEmpty else { return [[]] }
            return items.indices.flatMap { index in
                var rest = items
                let first = rest.remove(at: index)
                return permutations(rest).map { [first] + $0 }
            }
        }

        private func cheapest(_ example: Example) -> UInt? {
            let distances = Dictionary(
                uniqueKeysWithValues: ([0] + example.stops).map {
                    ($0, example.graph.shortestDistances(from: $0, using: .dijkstra(weight: .value)))
                }
            )
            return permutations(example.stops).compactMap { order in
                let route = [0] + order + (example.end.map { [$0] } ?? [])
                return zip(route, route.dropFirst()).reduce(UInt?.some(0)) { total, leg in
                    guard let total, let next = distances[leg.0]?[leg.1] else { return nil }
                    return total + next
                }
            }.min()
        }

        private func check(_ route: StopRoute<Int, WeightedGraph<Int, UInt>.EdgeDescriptor, UInt>, for example: Example) {
            #expect(Set(route.stops) == Set([0] + example.stops + (example.end.map { [$0] } ?? [])))
            #expect(route.path.edges.reduce(0) { $0 + example.graph[$1] } == route.cost)
            #expect(route.path.edges.map(\.source) == Array(route.path.vertices.dropLast()))
            #expect(route.path.edges.map(\.destination) == Array(route.path.vertices.dropFirst()))
            // The path passes the stops in the reported order. A round trip without stops stays where it is.
            var remaining = route.path.edges.isEmpty ? route.stops.prefix(0) : route.stops[...]
            for vertex in route.path.vertices where vertex == remaining.first { remaining.removeFirst() }
            #expect(remaining.isEmpty)
            #expect(route.path.source == 0)
            #expect(route.path.destination == example.end ?? route.stops.last)
        }

        @Test func exactRoutesMatchEveryPermutation() {
            var solved = 0
            for round in 0 ..< 150 {
                let example = randomExample(stops: round % 6, vertices: 10, edges: Int.random(in: 10 ... 40))
                let route = example.graph.shortestRoute(from: 0, to: example.end, visiting: example.stops, weight: .value, using: .exact)
                #expect(route?.cost == cheapest(example), "\(example)")
                if let route {
                    check(route, for: example)
                    #expect(route.isOptimal)
                    solved += 1
                }
            }
            #expect(solved > 20)
        }

        /// Local search may cost more, but it finds a route whenever there is one.
        @Test func localSearchFindsARouteWheneverThereIsOne() {
            var ratios: [Double] = []
            for round in 0 ..< 150 {
                let example = randomExample(stops: 1 + round % 9, vertices: 14, edges: Int.random(in: 14 ... 70))
                let exact = example.graph.shortestRoute(from: 0, to: example.end, visiting: example.stops, weight: .value, using: .exact)
                let quick = example.graph.shortestRoute(from: 0, to: example.end, visiting: example.stops, weight: .value, using: .localSearch)
                #expect((exact == nil) == (quick == nil), "\(example)")
                if let exact, let quick {
                    check(quick, for: example)
                    #expect(quick.cost >= exact.cost)
                    if exact.cost > 0 { ratios.append(Double(quick.cost) / Double(exact.cost)) }
                }
            }
            #expect(ratios.count > 20)
            #expect(ratios.reduce(0, +) / Double(ratios.count) < 1.1)
        }

        @Test func longListsUseLocalSearchByDefault() throws {
            var example = randomExample(stops: 40, vertices: 60, edges: 600)
            // A road around all places makes sure that there is a route.
            for vertex in 0 ..< 60 { example.graph.addEdge(from: vertex, to: (vertex + 1) % 60, value: 20) }
            let route = try #require(example.graph.shortestRoute(from: 0, to: 0, visiting: example.stops, weight: .value))
            #expect(!route.isOptimal)
            let short = try #require(example.graph.shortestRoute(from: 0, to: 0, visiting: example.stops.prefix(12), weight: .value))
            #expect(short.isOptimal)
        }
    #endif

    @Test func aCancelledTaskGetsNoRoute() async {
        let street = street
        let result = await Task { () -> Bool in
            withUnsafeCurrentTask { $0?.cancel() }
            return (try? street.withTaskCancellation { $0.shortestRoute(from: "A", to: "E", visiting: ["C"])?.cost }) == nil
        }.value
        #expect(result)
    }
}
