#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct LongestPathTests {
        private func tasks() -> KeyedGraph<String, Int, Int> {
            var tasks = KeyedGraph<String, Int, Int>(vertices: 0 ..< 5) { ["design", "build", "test", "docs", "ship"][$0] }
            for (first, then, days) in [
                ("design", "build", 3), ("build", "test", 5), ("design", "docs", 4), ("docs", "ship", 2), ("test", "ship", 1),
            ] {
                tasks.addEdge(from: first, to: then, value: days)
            }
            return tasks
        }

        @Test func theCriticalPathDeterminesTheSchedule() throws {
            let tasks = tasks()
            let critical = try #require(tasks.longestPath(weight: .value { $0 }))
            #expect(critical.vertices == ["design", "build", "test", "ship"])
            #expect(critical.edges.reduce(0) { $0 + tasks[$1] } == 9)
            #expect(critical.source == "design")
            #expect(critical.destination == "ship")
        }

        @Test func endpointsLimitTheSearch() {
            let tasks = tasks()
            #expect(tasks.longestPath(from: "docs", to: "ship", weight: .value { $0 })?.vertices == ["docs", "ship"])
            #expect(tasks.longestPath(from: "docs", to: "docs", weight: .value { $0 })?.vertices == ["docs"])
            #expect(tasks.longestPath(from: "ship", to: "design", weight: .value { $0 }) == nil)
        }

        @Test func routeQueriesReadLazyAdjacencyOnceAndBreakTiesInDiscoveryOrder() {
            let neighbors = [[2, 1, 4], [3], [3], [], [4]]
            var reads = Array(repeating: 0, count: neighbors.count)
            let graph = LazyIncidenceGraph { (vertex: Int) in
                reads[vertex] += 1
                return neighbors[vertex]
            }
            #expect(graph.pathCount(from: 0, to: 3) == 2)
            #expect(reads == [1, 1, 1, 1, 1])
            #expect(graph.longestPath(from: 0, to: 3, weight: .uniform(1))?.vertices == [0, 2, 3])
            #expect(reads == [2, 2, 2, 2, 2])
        }

        @Test func theHeaviestOfParallelEdgesIsUsed() {
            var graph = KeyedGraph<String, Int, Int>(vertices: 0 ..< 2) { ["a", "b"][$0] }
            for weight in [2, 7, 4] { graph.addEdge(from: "a", to: "b", value: weight) }
            #expect(graph.longestPath(from: "a", to: "b", weight: .value { $0 })?.edges.map { graph[$0] } == [7])
            #expect(graph.longestPath(weight: .value { $0 })?.edges.map { graph[$0] } == [7])
        }

        @Test func cyclesOnARouteLeaveNoLongestPath() {
            let graph = InlineGraph(edges: [("a", "b"), ("b", "b"), ("b", "c"), ("c", "d")])
            #expect(graph.longestPath(from: "a", to: "c", weight: .uniform(1)) == nil)
            #expect(graph.longestPath(from: "c", to: "d", weight: .uniform(1))?.vertices == ["c", "d"])
            #expect(graph.longestPath(weight: .uniform(1)) == nil)
        }

        @Test func negativeWeightsAreSkippedUnlessRequired() {
            var graph = KeyedGraph<String, Int, Int>(vertices: 0 ..< 3) { ["a", "b", "c"][$0] }
            graph.addEdge(from: "a", to: "b", value: -5)
            graph.addEdge(from: "b", to: "c", value: 2)
            #expect(graph.longestPath(weight: .value { $0 })?.vertices == ["b", "c"])
            #expect(graph.longestPath(from: "a", to: "c", weight: .value { $0 })?.vertices == ["a", "b", "c"])
        }

        @Test func anEmptyGraphHasNoPath() {
            #expect(KeyedGraph<String, Int, Int>().longestPath(weight: .uniform(1)) == nil)
        }

        /// Weights differ per edge and include negative values, so ties and edge counts cannot hide a mistake.
        @Test func matchesEnumerationOnEverySmallAcyclicGraph() {
            func weight(_ edge: SimpleEdge<Int>) -> Int { [3, -2, 7, 1, 5, -4][(edge.source * 5 + edge.destination) % 6] }
            func total(_ edges: [SimpleEdge<Int>]) -> Int { edges.reduce(0) { $0 + weight($1) } }
            for graph in smallAcyclicGraphs(vertexCount: 5) {
                let costs = routes(in: graph, from: 0, to: 4).map(total)
                let shortest = graph.shortestPath(from: 0, to: 4, using: .dag(weight: .edge(weight)))
                #expect(shortest.map { total($0.edges) } == costs.min(), "\(graph.edges())")
                let expected = costs.max()
                let found = graph.longestPath(from: 0, to: 4, weight: .edge(weight))
                #expect(found.map { total($0.edges) } == expected, "\(graph.edges())")

                let overall = (0 ..< 5).flatMap { source in (0 ..< 5).flatMap { routes(in: graph, from: source, to: $0) } }.map(total).max()
                #expect(graph.longestPath(weight: .edge(weight)).map { total($0.edges) } == overall, "\(graph.edges())")
            }
        }
    }
#endif
