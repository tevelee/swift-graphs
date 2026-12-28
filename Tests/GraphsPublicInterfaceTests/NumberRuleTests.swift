import Graphs
import Testing

/// The examples of the "Numbers and overflow" guide.
struct NumberRuleTests {
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        private static let roads = WeightedGraph<String, UInt8>(edges: [("Depot", "Hub", 200), ("Hub", "Shop", 100)])

        @Test func aRouteWhoseCostDoesNotFitIsNoRoute() {
            #expect(Self.roads.shortestDistance(from: "Depot", to: "Shop", using: .dijkstra()) == nil)
            #expect(Self.roads.shortestPath(from: "Depot", to: "Shop", using: .dijkstra()) == nil)
            #expect(Self.roads.shortestPaths(from: "Depot", using: .bellmanFord(weight: .value)).distance(to: "Shop") == .infinite)
        }

        @Test func aWiderTypeAddsUpNarrowValues() {
            #expect(Self.roads.shortestDistance(from: "Depot", to: "Shop", using: .dijkstra(weight: .value { UInt($0) })) == 300)
        }

        @Test func anInfiniteCostIsStillACost() {
            let detours = WeightedGraph<String, Double>(edges: [("Depot", "Hub", 1), ("Hub", "Shop", .infinity), ("Hub", "Port", 2)])
            let weight = CostDefinition<WeightedGraph<String, Double>, Nonnegative<Double>>.nonnegative(.value)
            #expect(detours.shortestDistance(from: "Depot", to: "Shop", using: .dijkstra(weight: weight)) == .infinity)
            let route = detours.shortestPath(from: "Depot", to: "Shop", using: .aStar(weight: weight, heuristic: .uniform(0)))
            #expect(route?.vertices == ["Depot", "Hub", "Shop"])
            #expect(detours.shortestPaths(from: "Depot", using: .bellmanFord(weight: .value)).distance(to: "Shop") == Cost<Double>.finite(.infinity))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func anAcyclicRouteWhoseCostDoesNotFitIsNoRoute() {
            let plan = WeightedGraph<String, UInt8>(edges: [("Dig", "Build", 200), ("Build", "Paint", 100)])
            #expect(plan.shortestPath(from: "Dig", to: "Paint", using: .dag(weight: .value)) == nil)
            #expect(plan.longestPath(from: "Dig", to: "Paint", weight: .value) == nil)
            #expect(plan.longestPath(weight: .value) == nil)
            #expect(plan.longestPath(weight: .value { UInt($0) })?.vertices == ["Dig", "Build", "Paint"])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func anAssignmentIgnoresTheSizeOfItsTotal() throws {
            let offers = WeightedGraph<String, UInt8>(edges: [
                ("Ada", "early", 200), ("Ada", "late", 250), ("Ben", "early", 150), ("Ben", "late", 220), ("Cleo", "early", 250), ("Cleo", "night", 255),
            ])
            let shifts = try #require(offers.bipartiteView(partition: { ["early", "late", "night"].contains($0) ? .right : .left }))
            let cheapest = shifts.maximumMatching(using: .hungarian(minimizing: .value))
            #expect(["Ada", "Ben", "Cleo"].map { cheapest.partner(of: $0) } == ["late", "early", "night"])
            let highest = shifts.maximumMatching(using: .hungarian(maximizing: .value))
            #expect(["Ada", "Ben", "Cleo"].map { highest.partner(of: $0) } == ["early", "late", "night"])
        }

        /// The largest cost for which the sums over nine workers are added as machine words.
        private static let widestMachineWord = Int(UInt.max / (16 * 9))

        /// Each worker first takes the cheap shift with their number. Worker 8 can only take shift 0, so everyone moves on by one.
        /// The search adds up all costs along the way.
        @Test(arguments: [1, widestMachineWord, widestMachineWord + 1, .max]) func anAssignmentIgnoresTheSizeOfIntermediateSums(cost: Int) throws {
            let workers = 0 ... 8
            let first = 100
            var costs = WeightedGraph<Int, Int>(edges: workers.dropLast().flatMap { [($0, first + $0, -cost), ($0, first + $0 + 1, cost)] })
            costs.addEdge(from: 8, to: first, value: cost)
            let shifts = try #require(costs.bipartiteView(partition: { workers.contains($0) ? .left : .right }))
            let assignment = shifts.maximumMatching(using: .hungarian(minimizing: shifts.costFromBase(.value)))
            #expect(workers.map { assignment.partner(of: $0) } == workers.map { $0 == 8 ? first : first + $0 + 1 })
        }

        #if compiler(>=6.2) && (os(macOS) || os(Linux))
            @Test func aTotalThatDoesNotFitStopsTheProgram() async {
                await #expect(processExitsWith: .failure) {
                    let pipes = WeightedGraph<Int, UInt8>(edges: [(0, 1, 200), (0, 1, 200)])
                    _ = pipes.flow(from: 0, to: 1).maximum(capacity: .value)
                }
            }
        #endif
    #endif
}
