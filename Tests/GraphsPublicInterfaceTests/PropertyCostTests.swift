import Graphs
import Testing

#if canImport(simd)
    import simd
#endif

private enum Toll: EdgeProperty { static let defaultValue = 0 }

// The documented way to name a property is on the stored value type, so these
// tests must not extend the `EdgeProperties` protocol instead.
extension EdgePropertyValues {
    fileprivate var toll: Int {
        get { self[Toll.self] }
        set { self[Toll.self] = newValue }
    }
}

struct PropertyCostTests {
    @Test func costReadsAPropertyNamedOnTheStoredValues() throws {
        var roads = AdjacencyList()
        let start = roads.addVertex()
        let end = roads.addVertex()
        let added = roads.addEdge(from: start, to: end) { $0.toll = 7 }
        let road = try #require(added)

        let byKeyPath = CostDefinition<AdjacencyList, Int>.property(\.toll)
        let byClosure = CostDefinition<AdjacencyList, Int>.property { $0.toll * 2 }

        #expect(byKeyPath.costToExplore(road, roads) == 7)
        #expect(byClosure.costToExplore(road, roads) == 14)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightedSearchInfersThePropertyFromTheGraph() {
            var roads = AdjacencyList()
            let start = roads.addVertex()
            let detour = roads.addVertex()
            let end = roads.addVertex()
            roads.addEdge(from: start, to: end) { $0.toll = 9 }
            roads.addEdge(from: start, to: detour) { $0.toll = 2 }
            roads.addEdge(from: detour, to: end) { $0.toll = 3 }

            let path = roads.shortestPath(from: start, to: end, using: .dijkstra(weight: .nonnegative(.property(\.toll))))

            #expect(path?.vertices == [start, detour, end])
        }
    #endif

    #if canImport(simd) && (!GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING)
        @Test func coordinateHeuristicReadsAPropertyNamedOnTheStoredValues() {
            var map = AdjacencyList()
            let start = map.addVertex { $0.position = [0, 0] }
            let goal = map.addVertex { $0.position = [3, 4] }

            let straight = Heuristic<AdjacencyList, Double>.euclideanDistance(to: goal, of: \.position)

            #expect(straight.estimatedCost(start, map) == 5)
        }
    #endif
}

#if canImport(simd)
    private enum Position: VertexProperty { static let defaultValue = SIMD2<Double>.zero }

    extension VertexPropertyValues {
        fileprivate var position: SIMD2<Double> {
            get { self[Position.self] }
            set { self[Position.self] = newValue }
        }
    }
#endif
