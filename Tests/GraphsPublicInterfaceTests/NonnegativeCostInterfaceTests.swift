import Graphs
import Testing

private enum Fare: EdgeProperty { static let defaultValue = 0.0 }
extension EdgePropertyValues {
    fileprivate var fare: Double {
        get { self[Fare.self] }
        set { self[Fare.self] = newValue }
    }
}

struct NonnegativeCostInterfaceTests {
    struct Ride: EdgeProtocol {
        let source, destination: String
        let minutes: Int
    }

    @Test func edgeFieldAndClosure() {
        let ride = Ride(source: "A", destination: "B", minutes: 3)
        let graph = InlineGraph(edges: [ride])
        let minutes = CostDefinition<InlineGraph<String, Ride>, Nonnegative<Int>>.nonnegativeEdge(\.minutes)
        #expect(minutes.costToExplore(ride, graph).distance == 3)
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            let path = graph.shortestPath(from: "A", to: "B", weight: .nonnegativeEdge(\.minutes))
            #expect(path?.vertices == ["A", "B"])
            let cost: Int? = graph.shortestDistance(from: "A", to: "B", using: .dijkstra(weight: .nonnegativeEdge { $0.minutes * 2 }))
            #expect(cost == 6)
        #endif
    }

    @Test func propertyAndKeyedValue() throws {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let edge = try #require(graph.addEdge(from: a, to: b) { $0.fare = 2.5 })
        let price = CostDefinition<AdjacencyList, Nonnegative<Double>>.nonnegativeProperty(\.fare)
        #expect(price.costToExplore(edge, graph).distance == 2.5)

        var trips = KeyedGraph<String, NoValue, Int>()
        trips.addVertex("A")
        trips.addVertex("B")
        trips.addEdge(from: "A", to: "B", value: 0)
        let value = CostDefinition<KeyedGraph<String, NoValue, Int>, Nonnegative<Int>>.nonnegativeValue(\.self)
        let trip = try #require(trips.edge(from: "A", to: "B"))
        #expect(value.costToExplore(trip, trips).distance == 0)
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            #expect(graph.shortestPath(from: a, to: b, weight: .nonnegativeProperty(\.fare))?.vertices == [a, b])
            #expect(trips.shortestPath(from: "A", to: "B", weight: .nonnegativeValue(\.self))?.vertices == ["A", "B"])
        #endif
    }
}
