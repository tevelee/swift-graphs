import Graphs
import Testing

struct HasPathTests {
    private let trains = WeightedGraph<String, UInt> {
        ("London", "Paris", 2)
        ("Paris", "Rome", 11)
        ("Oslo", "London", 9)
    }

    @Test func followsEdgeDirection() {
        #expect(trains.hasPath(from: "London", to: "Rome"))
        #expect(!trains.hasPath(from: "Rome", to: "London"))
        #expect(trains.undirected().hasPath(from: "Rome", to: "London"))
    }

    @Test func aVertexReachesItself() {
        #expect(trains.hasPath(from: "Rome", to: "Rome"))
        #expect(trains.reachableVertices(from: "Rome") == ["Rome"])
    }

    @Test func stopsAtTheDestination() {
        // The rule never runs out of vertices, so a full traversal would not finish.
        var expanded = 0
        let numbers = LazyIncidenceGraph { (n: Int) -> [Int] in
            expanded += 1
            return [n + 1]
        }
        #expect(numbers.hasPath(from: 0, to: 40))
        #expect(expanded <= 41)
    }

    @Test func agreesWithReachability() {
        let vertices = trains.vertices()
        for source in vertices {
            let reached = trains.reachableVertices(from: source)
            for destination in vertices { #expect(trains.hasPath(from: source, to: destination) == reached.contains(destination)) }
        }
    }
}
