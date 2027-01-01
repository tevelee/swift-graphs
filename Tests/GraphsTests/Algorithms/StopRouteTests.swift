#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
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

        private final class SinglePassRoads: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = SimpleEdge<Int>

            let neighbors: [[Int]]
            let rows: [AnyIterator<EdgeDescriptor>]
            var opened: [Int] = []

            init(_ neighbors: [[Int]]) {
                self.neighbors = neighbors
                rows = neighbors.enumerated().map { source, targets in
                    AnyIterator(targets.map { EdgeDescriptor(source: source, destination: $0) }.makeIterator())
                }
            }

            func source(of edge: EdgeDescriptor) -> Int? { edge.source }
            func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
            func outDegree(of vertex: Int) -> Int { neighbors[vertex].count }
            func outgoingEdges(of vertex: Int) -> AnyIterator<EdgeDescriptor> {
                opened.append(vertex)
                return rows[vertex]
            }
        }

        @Test func roundTripsShareSinglePassEdgesAcrossLegs() throws {
            let graph = SinglePassRoads([[1], [0]])
            let round = try #require(graph.shortestRoute(from: 0, to: 0, visiting: [1]))
            #expect(round.path.vertices == [0, 1, 0])
            #expect(round.cost == 2)
            #expect(graph.opened.sorted() == [0, 1])
        }

        @Test func comparingStopOrdersKeepsTheCheaperLegOnSinglePassRows() {
            // Going to 1 first costs 8 + 9. Going to 2 first costs 6 + 5.
            let prices: [[UInt]] = [[0, 8, 6], [0, 0, 9], [0, 5, 0]]
            let weight = CostDefinition<SinglePassRoads, UInt> { edge, _ in prices[edge.source][edge.destination] }
            for exact in [true, false] {
                let graph = SinglePassRoads([[1, 2], [2], [1]])
                let route =
                    exact
                    ? graph.shortestRoute(from: 0, visiting: [1, 2], weight: weight)
                    : graph.shortestRoute(from: 0, visiting: [1, 2], using: .twoOpt(weight: weight))
                #expect(route?.path.vertices == [0, 2, 1])
                #expect(route?.cost == 11)
                #expect(graph.opened.sorted() == [0, 1, 2])
            }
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
            #expect(oneWay.shortestRoute(from: "A", to: "D", visiting: ["B", "C"], using: .twoOpt(using: .bfs())) == nil)
            #expect(oneWay.shortestRoute(from: "A", to: "A", visiting: ["B"]) == nil)
            #expect(oneWay.shortestRoute(from: "D", visiting: ["A"]) == nil)
        }

        @Test func theSearchThatMeasuresTheLegsCanBeChosen() throws {
            let best = try #require(street.shortestRoute(from: "C", to: "C", visiting: ["E", "B"], using: .heldKarp(using: .bfs())))
            #expect(best.cost == 6)
            #expect(best.isOptimal)
            let good = try #require(street.shortestRoute(from: "C", to: "C", visiting: ["E", "B"], using: .twoOpt(using: .bfs())))
            #expect(good.cost == 6)
            #expect(!good.isOptimal)
            // D is out of bounds, so E is out of reach.
            #expect(street.shortestRoute(from: "C", visiting: ["E"], using: .heldKarp(using: .bfs().excluding(["D"]))) == nil)
        }

        @Test func observersSeeTheLegsAndTheChosenOrder() throws {
            var legs: [StopLeg<String, Int>] = []
            var orders: [[String]] = []
            typealias Strategy = HeldKarp<BreadthFirstSearch<InlineGraph<String, SimpleEdge<String>>>>
            let strategy = Strategy(using: .init())
                .observing(Strategy.EventCases.legMeasured) { legs.append($0) }
                .observing(Strategy.EventCases.orderSelected) { orders.append($0) }
            let route = try #require(street.shortestRoute(from: "A", to: "E", visiting: ["D", "B"], using: strategy))
            #expect(orders == [["B", "D"]])
            #expect(route.stops == ["A", "B", "D", "E"])
            // Two stops and an endpoint on each side: every row skips the leg from a stop to itself.
            #expect(legs.count == 7)
            #expect(legs.contains(StopLeg(source: "D", destination: "B", distance: 2)))
        }

        @Test func twoOptReportsEveryImprovement() throws {
            var starts = 0
            var last: [String: Int] = [:]
            let strategy = TwoOpt(using: BreadthFirstSearch<InlineGraph<String, SimpleEdge<String>>>()).observing { event in
                switch event {
                    case .orderStarted: starts += 1
                    case .sectionReversed(let order), .stopsRelocated(let order), .orderSelected(let order):
                        last = Dictionary(uniqueKeysWithValues: zip(order, order.indices))
                    case .legMeasured: break
                }
            }
            let route = try #require(street.shortestRoute(from: "A", to: "E", visiting: ["D", "B", "C"], using: strategy))
            #expect(starts == 2)
            #expect(last == ["B": 0, "C": 1, "D": 2])
            #expect(route.cost == 4)
        }

        @Test func strategiesReadTheStoredWeight() throws {
            let roads = WeightedGraph<String, UInt>(edges: [("A", "B", 9), ("A", "C", 1), ("C", "B", 2), ("B", "C", 1)])
            #expect(roads.shortestRoute(from: "A", visiting: ["B", "C"], using: .heldKarp())?.cost == UInt(3))
            #expect(roads.shortestRoute(from: "A", visiting: ["B", "C"], using: .twoOpt())?.cost == UInt(3))
            #expect(roads.shortestRoute(from: "A", visiting: ["B", "C"], using: .heldKarp(using: .dijkstra()))?.cost == UInt(3))
        }

        /// Without relocations only reversals remain, which can end at a worse order but never at a wrong one.
        @Test func relocationsAreConfigurable() {
            for round in 0 ..< 60 {
                let example = randomExample(stops: 3 + round % 6, vertices: 12, edges: 70)
                let best = example.graph.shortestRoute(from: 0, to: example.end, visiting: example.stops, using: .heldKarp(weight: .value))
                var relocations = 0
                typealias Strategy = TwoOpt<Dijkstra<WeightedGraph<Int, UInt>, UInt>>
                let reversals = Strategy(using: .init(weight: .value)).relocatingStops(upTo: 0)
                let route = example.graph.shortestRoute(
                    from: 0,
                    to: example.end,
                    visiting: example.stops,
                    using: reversals.observing(Strategy.EventCases.stopsRelocated) { _ in relocations += 1 }
                )
                #expect(relocations == 0)
                #expect((best == nil) == (route == nil))
                if let best, let route {
                    check(route, for: example)
                    #expect(route.cost >= best.cost)
                }
            }
        }

        @Test func relocationsCanBeUnlimited() throws {
            let roads = WeightedGraph<Int, UInt>(edges: (0 ..< 6).flatMap { a in (0 ..< 6).map { b in (a, b, UInt(a.distance(to: b).magnitude)) } })
            for stops in 0 ... 5 {
                let strategy = TwoOpt(using: Dijkstra<WeightedGraph<Int, UInt>, UInt>(weight: .value))
                let all = roads.shortestRoute(from: 0, visiting: (1 ... 5).suffix(stops), using: strategy.relocatingStops(upTo: stops))
                let unlimited = roads.shortestRoute(from: 0, visiting: (1 ... 5).suffix(stops), using: strategy.relocatingStops(upTo: .max))
                #expect(unlimited == all)
                #expect(unlimited?.cost == (stops == 0 ? 0 : 5))
            }
        }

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

        private func randomExample(stops: Int, vertices: Int, edges: Int, addingCycle: Bool = false) -> Example {
            var generator = SystemRandomNumberGenerator()
            return randomExample(stops: stops, vertices: vertices, edges: edges, addingCycle: addingCycle, using: &generator)
        }

        /// Some stops may be out of reach, unless a cycle through all vertices joins the random edges.
        private func randomExample(
            stops: Int,
            vertices: Int,
            edges: Int,
            addingCycle: Bool = false,
            using generator: inout some RandomNumberGenerator
        ) -> Example {
            var pairs = (0 ..< edges).map { _ in
                (
                    Int.random(in: 0 ..< vertices, using: &generator), Int.random(in: 0 ..< vertices, using: &generator),
                    UInt.random(in: 0 ... 20, using: &generator)
                )
            }
            if addingCycle {
                pairs += (0 ..< vertices).map { ($0, ($0 + 1) % vertices, UInt.random(in: 0 ... 20, using: &generator)) }
            }
            return Example(
                graph: WeightedGraph(vertices: Array(0 ..< vertices), edges: pairs),
                end: [nil, 0, 1].randomElement(using: &generator)!,
                stops: Array((2 ..< vertices).shuffled(using: &generator).prefix(stops))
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

        @Test func heldKarpMatchesEveryPermutation() {
            var solved = 0
            for round in 0 ..< 150 {
                let example = randomExample(stops: round % 6, vertices: 10, edges: Int.random(in: 10 ... 40))
                let route = example.graph.shortestRoute(from: 0, to: example.end, visiting: example.stops, using: .heldKarp(weight: .value))
                #expect(route?.cost == cheapest(example), "\(example)")
                if let route {
                    check(route, for: example)
                    #expect(route.isOptimal)
                    solved += 1
                }
            }
            #expect(solved > 20)
        }

        /// 2-opt may cost more, but it finds a route whenever there is one.
        @Test func twoOptFindsARouteWheneverThereIsOne() {
            var ratios: [Double] = []
            for round in 0 ..< 150 {
                let example = randomExample(stops: 1 + round % 9, vertices: 14, edges: Int.random(in: 14 ... 70))
                let exact = example.graph.shortestRoute(from: 0, to: example.end, visiting: example.stops, using: .heldKarp(weight: .value))
                let quick = example.graph.shortestRoute(from: 0, to: example.end, visiting: example.stops, using: .twoOpt(weight: .value))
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

        /// The car reaches the next town on one charge, but not the one after that. So a stop within reach does not lead to
        /// everything beyond it.
        @Test func stopsCanBeTooFarApartForOneLeg() throws {
            let road = WeightedGraph<String, UInt>(
                edges: [("Depot", "A"), ("A", "B"), ("B", "C")].flatMap { [($0.0, $0.1, 50), ($0.1, $0.0, 50)] }
            )
            let oneCharge = Dijkstra<WeightedGraph<String, UInt>, UInt>(weight: .value).withinCost(60)
            for stops in [["A", "B", "C"], ["C", "B", "A"], ["B", "A", "C"]] {
                let route = try #require(road.shortestRoute(from: "Depot", visiting: stops, using: .twoOpt(using: oneCharge)))
                #expect(route.stops == ["Depot", "A", "B", "C"])
                #expect(route.cost == 150)
            }
            #expect(road.shortestRoute(from: "Depot", visiting: ["A", "C"], using: .twoOpt(using: oneCharge)) == nil)
        }

        /// 2-opt can miss a route when each leg has a limit, but it finds nearly all of them and never exceeds the limit.
        @Test func twoOptFindsMostRoutesWithLimitedLegs() {
            struct Generator: RandomNumberGenerator {
                var state: UInt64 = 884
                mutating func next() -> UInt64 {
                    state = state &* 6_364_136_223_846_793_005 &+ 1
                    return state
                }
            }
            var generator = Generator()
            var (possible, found) = (0, 0)
            for round in 0 ..< 400 {
                let edges = Int.random(in: 30 ... 90, using: &generator)
                let example = randomExample(stops: 2 + round % 7, vertices: 14, edges: edges, using: &generator)
                let limited = Dijkstra<WeightedGraph<Int, UInt>, UInt>(weight: .value).withinCost(15)
                let exact = example.graph.shortestRoute(from: 0, to: example.end, visiting: example.stops, using: .heldKarp(using: limited))
                let quick = example.graph.shortestRoute(from: 0, to: example.end, visiting: example.stops, using: .twoOpt(using: limited))
                if exact != nil { possible += 1 }
                guard let quick else { continue }
                found += 1
                check(quick, for: example)
                #expect(exact.map { $0.cost <= quick.cost } == true, "\(example)")
                for (start, stop) in zip(quick.stops, quick.stops.dropFirst()) {
                    #expect(example.graph.shortestDistance(from: start, to: stop, using: .dijkstra(weight: .value)).map { $0 <= 15 } == true)
                }
            }
            #expect(possible > 50)
            #expect(found * 10 > possible * 8, "\(found) of \(possible)")
        }

        /// Only the cost of the result has to fit. Orders on the way to it can cost more than the weight type holds.
        @Test func anOrderTooExpensiveToAddUpIsSkipped() throws {
            let roads = WeightedGraph<String, UInt8>(edges: [
                ("Depot", "North", 100), ("Depot", "East", 200), ("North", "East", 100), ("East", "North", 200),
            ])
            let exact = try #require(roads.shortestRoute(from: "Depot", visiting: ["East", "North"], using: .heldKarp(weight: .value)))
            let quick = try #require(roads.shortestRoute(from: "Depot", visiting: ["East", "North"], using: .twoOpt(weight: .value)))
            for route in [exact, quick] {
                #expect(route.stops == ["Depot", "North", "East"])
                #expect(route.cost == 200)
            }
        }

        @Test func aRouteTooExpensiveToAddUpIsNil() {
            let roads = WeightedGraph<String, UInt8>(edges: [("Depot", "North", 200), ("North", "East", 100)])
            #expect(roads.shortestRoute(from: "Depot", visiting: ["North", "East"], using: .heldKarp(weight: .value)) == nil)
            #expect(roads.shortestRoute(from: "Depot", visiting: ["North", "East"], using: .twoOpt(weight: .value)) == nil)
            #expect(roads.shortestRoute(from: "Depot", to: "East", visiting: ["North"], using: .heldKarp(weight: .value)) == nil)
        }

        /// Compares costs that are often too large for the weight type with the same costs in a wider one.
        @Test func smallWeightTypesFindTheSameRoutes() {
            var (solved, tooExpensive) = (0, 0)
            for round in 0 ..< 200 {
                let wide = WeightedGraph<Int, UInt>(
                    vertices: Array(0 ..< 7),
                    edges: (0 ..< 30).map { _ in (Int.random(in: 0 ..< 7), Int.random(in: 0 ..< 7), UInt.random(in: 20 ... 130)) }
                )
                let narrow = wide.mapEdgeValues { UInt8($0) }
                let stops = Array(1 ... 1 + round % 5)
                let exact = wide.shortestRoute(from: 0, visiting: stops, using: .heldKarp(weight: .value))
                let route = narrow.shortestRoute(from: 0, visiting: stops, using: .heldKarp(weight: .value))
                if let exact, exact.cost <= 255 {
                    #expect(route.map { UInt($0.cost) } == exact.cost)
                    solved += 1
                } else {
                    #expect(route == nil)
                    tooExpensive += 1
                }
                if let quick = narrow.shortestRoute(from: 0, visiting: stops, using: .twoOpt(weight: .value)) {
                    #expect(quick.path.edges.reduce(0) { $0 + wide[$1] } == UInt(quick.cost))
                    #expect(exact.map { $0.cost <= UInt(quick.cost) } == true)
                }
            }
            #expect(solved > 20)
            #expect(tooExpensive > 20)
        }

        @Test func longListsUseTwoOptByDefault() throws {
            let example = randomExample(stops: 40, vertices: 60, edges: 600, addingCycle: true)
            let route = try #require(example.graph.shortestRoute(from: 0, to: 0, visiting: example.stops, weight: .value))
            #expect(!route.isOptimal)
            let short = try #require(example.graph.shortestRoute(from: 0, to: 0, visiting: example.stops.prefix(12), weight: .value))
            #expect(short.isOptimal)
        }

        @Test func aCancelledTaskGetsNoRoute() async {
            let street = street
            let result = await Task { () -> Bool in
                withUnsafeCurrentTask { $0?.cancel() }
                return (try? street.withTaskCancellation { $0.shortestRoute(from: "A", to: "E", visiting: ["C"])?.cost }) == nil
            }.value
            #expect(result)
        }
    }
#endif
