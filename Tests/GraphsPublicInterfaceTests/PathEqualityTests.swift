import Graphs
import Testing

struct PathEqualityTests {
    private typealias Roads = WeightedGraph<String, Int>

    private let roads = Roads {
        ("SF", "LA", 380)
        ("SF", "LA", 410)
        ("LA", "San Diego", 120)
        ("SF", "San Diego", 500)
    }

    @Test func routesFromDifferentStrategiesCompareEqual() throws {
        let fewest = try #require(roads.shortestPath(from: "SF", to: "San Diego"))
        #expect(roads.shortestPath(from: "SF", to: "San Diego", using: .bfs()) == fewest)
        let detour = try #require(roads.shortestPath(from: "SF", until: { $0 == "LA" }))
        #expect(detour != fewest)
    }

    @Test func parallelEdgesMakeDifferentRoutes() throws {
        let first = try #require(roads.edges(from: "SF", to: "LA").first)
        let second = try #require(roads.edges(from: "SF", to: "LA").last)
        let routes = [first, second, first].map { GraphPath(source: "SF", destination: "LA", vertices: ["SF", "LA"], edges: [$0]) }
        #expect(routes[0].vertices == routes[1].vertices)
        #expect(routes[0] != routes[1])
        #expect(Set(routes).count == 2)
    }

    @Test func aRouteCanBeADictionaryKey() throws {
        let route = try #require(roads.shortestPath(from: "SF", to: "San Diego"))
        var trips: [PathIn<Roads>: Int] = [:]
        trips[route, default: 0] += 1
        trips[route, default: 0] += 1
        #expect(trips == [route: 2])
    }

    @Test func comparingNeedsOnlyEquatableParts() {
        struct Stop: Equatable { var name: String }
        func waiting(at name: String) -> GraphPath<Stop, Int> {
            GraphPath(source: Stop(name: name), destination: Stop(name: name), vertices: [Stop(name: name)], edges: [])
        }
        let paths = ["A", "A", "B"].map(waiting(at:))
        #expect(paths[0] == paths[1])
        #expect(paths[0] != paths[2])
    }
}
