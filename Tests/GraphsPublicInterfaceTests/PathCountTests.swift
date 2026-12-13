#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct PathCountTests {
        @Test func countsEveryRoute() {
            let graph = InlineGraph(edges: [("you", "a"), ("you", "b"), ("a", "c"), ("b", "c"), ("c", "out"), ("b", "out")])
            #expect(graph.pathCount(from: "you", to: "out") == 3)
            #expect(graph.pathCount(from: "out", to: "you") == 0)
            #expect(graph.pathCount(from: "you", to: "you") == 1)
        }

        @Test func parallelEdgesAreSeparateRoutes() {
            let graph = InlineGraph(edges: [("a", "b"), ("a", "b"), ("b", "c"), ("b", "c"), ("b", "c")])
            #expect(graph.pathCount(from: "a", to: "c") == 6)
        }

        @Test func onlyCyclesOnARouteMakeTheCountInfinite() {
            let onRoute = InlineGraph(edges: [("a", "b"), ("b", "b"), ("b", "c")])
            #expect(onRoute.pathCount(from: "a", to: "c") == nil)
            let throughGoal = InlineGraph(edges: [("a", "b"), ("b", "a")])
            #expect(throughGoal.pathCount(from: "a", to: "b") == nil)
            let beside = InlineGraph(edges: [("a", "b"), ("a", "x"), ("x", "y"), ("y", "x"), ("z", "a"), ("z", "z")])
            #expect(beside.pathCount(from: "a", to: "b") == 1)
        }

        @Test func pathCountIgnoresBranchesThatCannotReachTheDestination() {
            // The dead end has more routes than UInt8 can represent.
            let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
                if vertex == 0 { return [1, 1, 2] }
                if vertex == 1 || vertex >= 12 { return [] }
                return [vertex + 1, vertex + 1]
            }
            #expect(graph.pathCount(from: 0, to: 1, as: UInt8.self) == 2)
        }

        /// A ladder of 80 two-way choices has 2⁸⁰ routes, which needs a wider type than Int.
        @Test func countsInTheRequestedTypeWithoutListingPaths() {
            let ladder = LazyIncidenceGraph { (step: Int) in step < 80 ? [step + 1, step + 1] : [] }
            #expect(ladder.pathCount(from: 0, to: 62) == 1 << 62)
            let expected = (0 ..< 80).reduce(1.0) { total, _ in total * 2 }
            #expect(ladder.pathCount(from: 0, to: 80, as: Double.self) == expected)
        }

        @Test func matchesEnumerationOnEverySmallAcyclicGraph() {
            for graph in smallAcyclicGraphs(vertexCount: 5) {
                #expect(graph.pathCount(from: 0, to: 4) == routes(in: graph, from: 0, to: 4).count, "\(graph.edges())")
            }
        }

        /// Routes are endless exactly when some vertex on a route can return to itself.
        @Test func everySmallGraphCountsRoutesUnlessOneCanRepeat() {
            for graph in smallDirectedGraphs(vertexCount: 3) {
                let reach = (0 ..< 3).map { graph.reachableVertices(from: $0) }
                let repeating = (0 ..< 3).filter { vertex in graph.successors(of: vertex).contains { reach[$0].contains(vertex) } }
                for source in 0 ..< 3 {
                    for destination in 0 ..< 3 {
                        let isEndless = repeating.contains { reach[source].contains($0) && reach[$0].contains(destination) }
                        let expected = isEndless ? nil : routes(in: graph, from: source, to: destination, limit: 3).count
                        #expect(graph.pathCount(from: source, to: destination) == expected, "\(source) to \(destination) in \(graph.edges())")
                    }
                }
            }
        }
    }
#endif
