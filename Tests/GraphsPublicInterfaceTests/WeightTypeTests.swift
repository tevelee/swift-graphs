#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    /// Every shortest-path strategy accepts the weights that Dijkstra's algorithm accepts.
    struct WeightTypeTests {
        private typealias Network = KeyedGraph<String, NoValue, Int>

        /// Two routes from a to d: a→b→d costs 5 and a→c→d costs 7.
        private func network() -> Network {
            var graph = Network()
            for name in ["a", "b", "c", "d"] { graph.addVertex(name) }
            for (source, destination, weight) in [("a", "b", 2), ("b", "d", 3), ("a", "c", 4), ("c", "d", 3), ("a", "d", 9)] {
                graph.addEdge(from: source, to: destination, value: weight)
            }
            return graph
        }

        private func expectCheapestRoutes<Weight: AdditiveArithmetic & Comparable>(
            by convert: @escaping (Int) -> Weight,
            sourceLocation: SourceLocation = #_sourceLocation
        ) {
            let graph = network()
            let weight = CostDefinition<Network, Weight>.value(convert)
            let best = ["a", "b", "d"]
            #expect(graph.shortestPath(from: "a", to: "d", using: .dijkstra(weight: .nonnegative(weight)))?.vertices == best, sourceLocation: sourceLocation)
            #expect(
                graph.shortestPath(from: "a", to: "d", using: .bidirectionalDijkstra(weight: .nonnegative(weight)))?.vertices == best,
                sourceLocation: sourceLocation
            )
            #expect(graph.shortestPath(from: "a", to: "d", using: .bellmanFord(weight: weight))?.vertices == best, sourceLocation: sourceLocation)
            #expect(graph.shortestPaths(from: "a", using: .spfa(weight: weight)).path(to: "d", in: graph)?.vertices == best, sourceLocation: sourceLocation)
            #expect(
                graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight)).path(from: "a", to: "d", in: graph)?.vertices == best,
                sourceLocation: sourceLocation
            )
            #expect(
                graph.shortestPathsForAllPairs(using: .johnson(weight: weight)).path(from: "a", to: "d", in: graph)?.vertices == best,
                sourceLocation: sourceLocation
            )
            #expect(
                graph.kShortestPaths(from: "a", to: "d", k: 1, using: .yen(weight: .nonnegative(weight))).first?.vertices == best,
                sourceLocation: sourceLocation
            )
            #expect(
                graph.contractionHierarchy(weight: .nonnegative(weight)).shortestPath(from: "a", to: "d")?.vertices == best,
                sourceLocation: sourceLocation
            )
            #expect(graph.contractionHierarchy(weight: .nonnegative(weight)).shortestPath(from: "a", to: "d")?.vertices == best, sourceLocation: sourceLocation)

            let routes = graph.kShortestPaths(from: "a", to: "d", k: 5, using: .yen(weight: .nonnegative(weight))).map(\.vertices)
            #expect(routes == [best, ["a", "c", "d"], ["a", "d"]], sourceLocation: sourceLocation)
            #expect(graph.kShortestPaths(from: "a", to: "d", k: 1, weight: .nonnegative(weight)).map(\.vertices) == [best], sourceLocation: sourceLocation)
            #expect(graph.allShortestPaths(from: "a", to: "d", weight: .nonnegative(weight)).map(\.vertices) == [best], sourceLocation: sourceLocation)
            #expect(
                graph.allShortestPaths(from: "a", until: { $0 == "d" }, weight: .nonnegative(weight)).map(\.vertices) == [best],
                sourceLocation: sourceLocation
            )

            let distances = graph.shortestPathsForAllPairs(using: .johnson(weight: weight))
            #expect(distances.distance(from: "a", to: "d") == .finite(convert(5)), sourceLocation: sourceLocation)
            let order = Array(graph.search(from: "a", using: .uniformCostSearch(weight: .nonnegative(weight))).map(\.currentVertex))
            #expect(order == ["a", "b", "c", "d"], sourceLocation: sourceLocation)
        }

        @Test func wholeNumbersMeasureRoutes() {
            expectCheapestRoutes { $0 }
        }

        @Test func floatingPointNumbersMeasureRoutes() {
            expectCheapestRoutes { Double($0) }
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func durationsMeasureRoutes() {
            expectCheapestRoutes { Duration.seconds($0) }
        }
    }
#endif
