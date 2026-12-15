#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing
    @Test func waitingChangesTheEarliestRoute() throws {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 2)
            (1, 2, 1)
            (0, 2, 9)
            (2, 1, 0)
        }
        func service(_ edge: WeightedGraph<Int, Int>.EdgeDescriptor, _ time: Int) -> Int? {
            if graph[edge] == 1 { return time <= 5 ? 6 : nil }
            return time + graph[edge]
        }
        var stops = [Int]()
        let trip = try #require(
            graph.earliestArrival(
                from: 0,
                to: 2,
                using: .timeDependentDijkstra(departingAt: 3, arrival: service).observing(.vertexExamined) { stops.append($0) }
            )
        )
        #expect(stops == [0, 1, 2])
        #expect(trip.time == 6)
        #expect(trip.path.vertices == [0, 1, 2])
        let late = graph.shortestPath(from: 0, until: { $0 == 2 }, using: .timeDependentDijkstra(departingAt: 4, arrival: service))
        #expect(late?.vertices == [0, 2])
        #expect(graph.shortestPath(from: 0, to: 2, using: .timeDependentDijkstra(departingAt: 4, arrival: service))?.vertices == [0, 2])
        #expect(graph.earliestArrival(from: 1, to: 2, using: .timeDependentDijkstra(departingAt: 7, arrival: service)) == nil)
        #expect(graph.earliestArrival(from: 1, to: 1, using: .timeDependentDijkstra(departingAt: 7, arrival: service))?.time == 7)
    }
#endif
