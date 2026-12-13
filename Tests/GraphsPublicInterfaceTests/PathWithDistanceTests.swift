import Graphs
import Testing

struct PathWithDistanceTests {
    @Test func unweightedResultsFollowTheConfiguredBFS() throws {
        let routes = InlineGraph(edges: [(0, 1), (0, 2), (2, 1)])
        let trip = try #require(routes.shortestPathWithDistance(from: 0, to: 1))
        #expect(trip.distance == 1 && trip.path.vertices == [0, 1])
        let start = try #require(routes.shortestPathWithDistance(from: 0, until: { $0 == 0 }))
        #expect(start.distance == 0 && start.path.edges.isEmpty)
        let route = routes.shortestPathWithDistance(
            from: 0,
            until: { $0 == 1 },
            using: .bfs().allowingTraversal { a, b in a != 0 || b != 1 }
        )
        let detour = try #require(route)
        #expect(detour.distance == 2 && detour.path.vertices == [0, 2, 1])
        #expect(routes.shortestPathWithDistance(from: 1, to: 0) == nil)
        #expect(routes.shortestPathWithDistance(from: 0, to: 0, using: .bfs().stoppingAfterDiscovering(0)) == nil)
    }

    @Test func bfsSkipsTheGoalRowUnlessItsVisitIsObserved() {
        var rows: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            rows.append(vertex)
            return vertex < 3 ? [vertex + 1] : []
        }
        let trip = graph.shortestPathWithDistance(from: 0, to: 1)
        #expect(trip?.distance == 1)
        #expect(rows == [0])

        var seen: [Int] = []
        let observed = graph.shortestPathWithDistance(
            from: 0,
            to: 1,
            using: .bfs().observing(.vertexExamined) { seen.append($0) }
        )
        #expect(observed?.path.vertices == trip?.path.vertices)
        #expect(seen == [0, 1])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func configuredSearchesStopAtTheFirstMatchingVisit() {
            let roads = WeightedGraph<Int, UInt> {
                (0, 1, 2)
                (1, 2, 1)
                (2, 3, 1)
            }
            var seen: [Int] = []
            let search = DijkstraSearch<WeightedGraph<Int, UInt>, UInt>(edgeWeight: .value)
                .observing(.vertexExamined) { seen.append($0) }
            let trip = roads.shortestPathWithDistance(from: 0, to: 1, using: search)
            #expect(trip?.distance == 2)
            #expect(seen == [0, 1])

            seen.removeAll()
            let other = roads.shortestPathWithDistance(
                from: 0,
                until: { $0 > 0 },
                using: .aStar(weight: .value, heuristic: .uniform(0)).observing(.vertexExamined) { seen.append($0) }
            )
            #expect(other?.path.vertices == [0, 1])
            #expect(other?.distance == trip?.distance)
            #expect(seen == [0, 1])
        }

        @Test func pathAndDistanceUseOneGoalVisitAndTheChosenParallelEdge() throws {
            let trains = WeightedGraph<String, UInt> {
                ("Center", "Airport", 45)
                ("Center", "Junction", 15)
                ("Center", "Junction", 10)
                ("Junction", "Airport", 15)
            }
            var reads = 0
            let minutes = CostDefinition<WeightedGraph<String, UInt>, UInt> { edge, graph in
                reads += 1
                return graph[edge]
            }
            let trip = try #require(trains.shortestPathWithDistance(from: "Center", to: "Airport", weight: minutes))
            #expect(reads == 4)
            #expect(trip.distance == 25)
            #expect(trip.path.vertices == ["Center", "Junction", "Airport"])
            #expect(trip.path.edges.first == trains.edges(from: "Center", to: "Junction").last)

            var seen: [String] = []
            let observed = trains.shortestPathWithDistance(
                from: "Center",
                until: { $0 == "Airport" },
                using: .dijkstra(weight: .value).withinCost(25).observing(.vertexExamined) { seen.append($0) }
            )
            let goal = try #require(observed)
            #expect(seen == trip.path.vertices)
            #expect(goal.path.edges == trip.path.edges && goal.distance == trip.distance)
            #expect(trains.shortestPathWithDistance(from: "Center", to: "Airport", using: .dijkstra(weight: .value).withinCost(24)) == nil)
            #expect(trains.shortestPathWithDistance(from: "Center", until: { $0 == "Airport" }, weight: .value)?.distance == 25)
        }

        @Test func aStarReturnsTravelDistanceInsteadOfPriority() throws {
            let roads = InlineGraph(edges: [(0, 1), (1, 2)])
            let trip = roads.shortestPathWithDistance(
                from: 0,
                to: 2,
                using: .aStar(weight: .nonnegative(.uniform(3)), heuristic: .uniform(0), calculateTotalCost: { cost, _ in 2 * cost })
                    .withinCost(6)
            )
            let result = try #require(trip)
            #expect(result.path.vertices == [0, 1, 2] && result.distance == 6)
        }
    #endif
}
