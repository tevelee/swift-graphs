#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct BidirectionalSearchTests {
        private typealias Network = KeyedGraph<String, Void, Int>

        private func network(_ edges: [(String, String, Int)]) -> Network {
            var graph = Network()
            for (source, destination, weight) in edges {
                graph[source] = ()
                graph[destination] = ()
                graph.addEdge(from: source, to: destination, value: weight)
            }
            return graph
        }

        /// The two searches cover the 20 steps between the endpoints, not the 1,000 vertices around them.
        @Test func stopsBetweenTheEndpoints() {
            var graph = AdjacencyList()
            let vertices = (0 ..< 1_000).map { _ in graph.addVertex() }
            for (a, b) in zip(vertices, vertices.dropFirst()) {
                graph.addEdge(from: a, to: b)
                graph.addEdge(from: b, to: a)
            }
            var examined = 0
            let path = graph.shortestPath(
                from: vertices[490],
                to: vertices[510],
                using: .bidirectionalDijkstra(weight: .nonnegative(.uniform(1))).observing(.vertexExamined) { _ in examined += 1 }
            )
            #expect(path?.vertices == Array(vertices[490 ... 510]))
            #expect(examined <= 44)
        }

        /// The searches first share `middle`, on a route that costs 10. The route that costs 9 crosses between
        /// two vertices that only one search each has settled.
        @Test func findsCheaperRouteThatMeetsOnAnEdge() {
            let graph = network([("s", "middle", 5), ("middle", "t", 5), ("s", "a", 3), ("a", "b", 3), ("b", "t", 3)])
            let search = BidirectionalDijkstra(on: graph, edgeWeight: .nonnegative(.value { $0 })).shortestPath(from: "s", to: "t")
            #expect(search.path?.vertices == ["s", "a", "b", "t"])
            #expect(search.totalDistance == .finite(9))
        }

        @Test func emptyRouteCostsNothing() {
            let search = BidirectionalDijkstra(on: network([("s", "t", 1)]), edgeWeight: .nonnegative(.value { $0 })).shortestPath(from: "s", to: "s")
            #expect(search.path?.vertices == ["s"])
            #expect(search.totalDistance == .finite(0))
        }

        /// A weight at the top of its range marks an edge to avoid. Comparing it must not overflow.
        @Test func edgesToAvoidDoNotOverflow() {
            let graph = network([("s", "wall", .max), ("s", "a", 4), ("a", "t", 4), ("wall2", "t", .max)])
            #expect(graph.shortestPath(from: "s", to: "t", using: .bidirectionalDijkstra(weight: .nonnegative(.value { $0 })))?.vertices == ["s", "a", "t"])
            let unsigned = CostDefinition<Network, UInt>.value { UInt($0) }
            #expect(graph.shortestPath(from: "s", to: "t", using: .bidirectionalDijkstra(weight: .nonnegative(unsigned)))?.vertices == ["s", "a", "t"])
        }

        @Test func skipsOverflowingMeetingsAndExtensions() {
            for (first, last) in [(1, Int.max), (Int.max, 1)] {
                let graph = network([("s", "a", first), ("a", "t", last), ("s", "b", 2), ("b", "t", 2)])
                let search = BidirectionalDijkstra(on: graph, edgeWeight: .nonnegative(.value { $0 })).shortestPath(from: "s", to: "t")
                #expect(search.path?.vertices == ["s", "b", "t"])
                #expect(search.totalDistance == .finite(4))
            }
        }

        /// Dijkstra's algorithm on the same random networks is the reference, with weights that include zero.
        @Test func costsMatchDijkstra() {
            var random = SplitMix(state: 11)
            var mismatches: [Int] = []
            for round in 0 ..< 3_000 {
                var graph = Network()
                let names = (0 ..< 9).map(String.init)
                for name in names { graph[name] = () }
                for source in names {
                    for destination in names where random.next() % 10 < 3 {
                        graph.addEdge(from: source, to: destination, value: Int(random.next() % 8))
                    }
                }
                let expected = graph.shortestDistance(from: "0", until: { $0 == "8" }, using: .dijkstra(weight: .nonnegative(.value { $0 })))
                let search = BidirectionalDijkstra(on: graph, edgeWeight: .nonnegative(.value { $0 })).shortestPath(from: "0", to: "8")
                let total = search.path.map { $0.edges.reduce(0) { $0 + graph[$1] } }
                let reported: Cost<Int> = expected.map { .finite($0) } ?? .infinite
                if total != expected || search.totalDistance != reported { mismatches.append(round) }
            }
            #expect(mismatches.isEmpty)
        }

        private struct SplitMix {
            var state: UInt64

            mutating func next() -> UInt64 {
                state &+= 0x9E37_79B9_7F4A_7C15
                var value = state
                value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
                value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
                return value ^ (value >> 31)
            }
        }
    }
#endif
