import Graphs

private enum Fare: EdgeProperty { static let defaultValue = 2 }

func costReaders() {
    typealias Cost = CostDefinition<AdjacencyList, Nonnegative<Int>>
    var graph = AdjacencyList()
    let a = graph.addVertex()
    let b = graph.addVertex()
    let link = graph.addEdge(from: a, to: b)!

    struct Ticket {
        let cents: Int
    }
    struct Trip {
        let fare: Ticket
    }
    typealias Network = WeightedGraph<Int, Trip>
    typealias Price = CostDefinition<Network, Nonnegative<Int>>
    let network = Network { (0, 1, Trip(fare: Ticket(cents: 90))) }
    let segment = network.edge(from: 0, to: 1)!

    #if RELEASED_0_13_0
        let key = Cost.nonnegativeProperty(Fare.self)
        let field = Cost.nonnegativeProperty { $0[Fare.self] + 1 }
        let edge = Cost.nonnegativeEdge { $0 == link ? 3 : 1 }
        let price = Price.nonnegativeValue(\.fare.cents)
        let make: (@escaping (Trip) -> Int) -> Price = Price.nonnegativeValue
    #else
        let key = Cost.nonnegative(.property(Fare.self))
        let field = Cost.nonnegative(.property { $0[Fare.self] + 1 })
        let edge = Cost.nonnegative(.edge { $0 == link ? 3 : 1 })
        let price = Price.nonnegative(.value(\.fare.cents))
        let make: (@escaping (Trip) -> Int) -> Price = { .nonnegative(.value($0)) }
    #endif

    graph[link][Fare.self] = 4
    precondition(graph.costs(key)[link].distance == 4)
    precondition(graph.costs(field)[link].distance == 5)
    precondition(graph.costs(edge)[link].distance == 3)
    precondition(network.costs(price)[segment].distance == 90)
    precondition(network.costs(make { $0.fare.cents / 2 })[segment].distance == 45)
    #if !CORE
        precondition(network.shortestDistance(from: 0, to: 1, using: .dijkstra(weight: price)) == 90)
    #endif
    print("Verified \(#function)")
}
