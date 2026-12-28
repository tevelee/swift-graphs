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

    @Test func wrappingAStoredReaderPreservesItsReadPolicy() throws {
        typealias Network = WeightedGraph<String, Ride>
        typealias Minutes = CostDefinition<Network, Int>
        let graph = Network {
            ("A", "B", Ride(source: "A", destination: "B", minutes: 3))
        }
        let edge = try #require(graph.edge(from: "A", to: "B"))
        let check: (Minutes) -> CostDefinition<Network, Nonnegative<Int>> = CostDefinition.nonnegative
        var reads = 0
        let minutes = Minutes.value { ride in
            reads += 1
            return ride.minutes
        }
        let costs = graph.costs(check(minutes))
        #expect(reads == 0)
        #expect(costs[edge].distance == 3)
        #expect(reads == 1)
        #expect(costs[edge].distance == 3)
        #expect(reads == 2)
    }

    @Test func edgeFieldAndClosure() {
        let ride = Ride(source: "A", destination: "B", minutes: 3)
        let graph = InlineGraph(edges: [ride])
        let minutes = CostDefinition<InlineGraph<String, Ride>, Nonnegative<Int>>.nonnegative(.edge(\.minutes))
        #expect(minutes.costToExplore(ride, graph).distance == 3)
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            let path = graph.shortestPath(from: "A", to: "B", weight: .nonnegative(.edge(\.minutes)))
            #expect(path?.vertices == ["A", "B"])
            let cost: Int? = graph.shortestDistance(from: "A", to: "B", using: .dijkstra(weight: .nonnegative(.edge { $0.minutes * 2 })))
            #expect(cost == 6)
        #endif
    }

    @Test func propertyAndKeyedValue() throws {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let edge = try #require(graph.addEdge(from: a, to: b) { $0.fare = 2.5 })
        let price = CostDefinition<AdjacencyList, Nonnegative<Double>>.nonnegative(.property(\.fare))
        #expect(price.costToExplore(edge, graph).distance == 2.5)

        var trips = KeyedGraph<String, NoValue, Int>()
        trips.addVertex("A")
        trips.addVertex("B")
        trips.addEdge(from: "A", to: "B", value: 0)
        let value = CostDefinition<KeyedGraph<String, NoValue, Int>, Nonnegative<Int>>.nonnegative(.value(\.self))
        let trip = try #require(trips.edge(from: "A", to: "B"))
        #expect(value.costToExplore(trip, trips).distance == 0)
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            #expect(graph.shortestPath(from: a, to: b, weight: .nonnegative(.property(\.fare)))?.vertices == [a, b])
            #expect(trips.shortestPath(from: "A", to: "B", weight: .nonnegative(.value(\.self)))?.vertices == ["A", "B"])
        #endif
    }
}
