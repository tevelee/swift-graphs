#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @testable import Graphs
    import Testing

    struct DijkstraTests {

        @Test func bidirectionalPathIncludesBothEndsOfOneEdge() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let edge = graph.addEdge(from: a, to: b)!
            let path = try #require(graph.shortestPath(from: a, to: b, using: .bidirectionalDijkstra(weight: .nonnegative(.uniform(0)))))
            #expect(path.vertices == [a, b])
            #expect(path.edges == [edge])
        }

        // MARK: - Core Behavior

        @Test func findsShortestPathAndFinalCosts() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let e = graph.addEdge(from: a, to: b) { $0.weight = 2 }!

            #expect(graph.shortestPath(from: a, to: b, using: .dijkstra(weight: .nonnegative(.property(\.weight))))?.vertices == [a, b])

            let res = DijkstraVisits(on: graph, from: a, edgeWeight: .nonnegative(.property(\.weight))).reduce(into: nil) { $0 = $1 }
            #expect(res?.distance(to: b) == 2.0)
            #expect(res?.shortestPath(to: b, in: graph)?.vertices == [a, b])
            #expect(graph[e].weight == 2)
        }

        // MARK: - Result Context API Coverage

        /// `predecessor(in:)`, `predecessorEdge()`, `vertices(in:)`, `edges(in:)` and `path(in:)`
        /// are currentVertex-based convenience methods on `DijkstraVisits.Visit`. They delegate to the
        /// explicit-vertex overloads using `currentVertex`. Only safe to call on non-source elements.
        @Test func dijkstraResultContextMethodsDuringIteration() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 2.0 }

            var pathLengths: [Int] = []
            var edgeLengths: [Int] = []
            for result in DijkstraVisits(on: graph, from: a, edgeWeight: .nonnegative(.property(\.weight))) {
                pathLengths.append(result.vertices(in: graph).count)
                edgeLengths.append(result.edges(in: graph).count)
                _ = result.path(in: graph)
                if result.currentVertex != a {
                    _ = result.predecessor(in: graph)
                    _ = result.predecessorEdge()
                }
            }

            // a: 1 vertex / 0 edges; b: 2 vertices / 1 edge; c: 3 vertices / 2 edges
            #expect(pathLengths == [1, 2, 3], "path vertex counts grow along the chain")
            #expect(edgeLengths == [0, 1, 2], "path edge counts grow along the chain")
        }

        /// `hasPath(to:)` returns true for reachable vertices and false for unreachable ones.
        /// `predecessor(of:in:)` returns the tree predecessor or nil for the source.
        @Test func dijkstraResultHasPathAndPredecessorForExplicitVertices() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let isolated = graph.addVertex { $0.label = "X" }
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 2.0 }

            let result = DijkstraVisits(on: graph, from: a, edgeWeight: .nonnegative(.property(\.weight))).reduce(into: nil) { $0 = $1 }
            #expect(result?.hasPath(to: a) == true, "source is always reachable")
            #expect(result?.hasPath(to: b) == true, "b reachable via a→b")
            #expect(result?.hasPath(to: c) == true, "c reachable via a→b→c")
            #expect(result?.hasPath(to: isolated) == false, "isolated vertex is not reachable")

            #expect(result?.predecessor(of: a, in: graph) == nil, "source has no predecessor")
            #expect(result?.predecessor(of: b, in: graph) == a, "b's predecessor is a")
            #expect(result?.predecessor(of: c, in: graph) == b, "c's predecessor is b")
        }

        // MARK: - Observation Support

        /// Exercises all five Dijkstra events through a composed observation pair.
        ///
        /// Graph: a→b(1), a→c(1), b→c(5).
        /// - `examineVertex` fires for each of the 3 vertices.
        /// - `examineEdge` fires for each of the 3 edges.
        /// - `edgeRelaxed` fires for a→b and a→c (both improve their targets).
        /// - `edgeNotRelaxed` fires for b→c (c already settled at cost 1 via a→c; b→c would cost 6).
        /// - `finishVertex` fires for each of the 3 vertices.
        @Test func composedObservationsReceiveAllEventsInOrder() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            // a→b and a→c cost 1; b→c costs 5 so c settles via a→c (dist=1), not b→c (dist=6)
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: a, to: c) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 5.0 }

            var examined1 = 0
            var examined2 = 0
            var examEdge1 = 0
            var examEdge2 = 0
            var relaxed1 = 0
            var relaxed2 = 0
            var notRelaxed1 = 0
            var notRelaxed2 = 0
            var finished1 = 0
            var finished2 = 0
            var observationOrder: [Int] = []

            DijkstraVisits(on: graph, from: a, edgeWeight: .nonnegative(.property(\.weight)))
                .observing { event in
                    observationOrder.append(1)
                    switch event {
                        case .vertexExamined: examined1 += 1
                        case .edgeExamined: examEdge1 += 1
                        case .edgeRelaxed: relaxed1 += 1
                        case .edgeNotRelaxed: notRelaxed1 += 1
                        case .vertexFinished: finished1 += 1
                    }
                }
                .observing { event in
                    observationOrder.append(2)
                    switch event {
                        case .vertexExamined: examined2 += 1
                        case .edgeExamined: examEdge2 += 1
                        case .edgeRelaxed: relaxed2 += 1
                        case .edgeNotRelaxed: notRelaxed2 += 1
                        case .vertexFinished: finished2 += 1
                    }
                }
                .forEach { _ in }

            #expect(examined1 == 3, "examineVertex fires once per vertex")
            #expect(examined2 == 3)
            #expect(examEdge1 == 3, "examineEdge fires once per edge (a→b, a→c, b→c)")
            #expect(examEdge2 == 3)
            #expect(relaxed1 == 2, "a→b and a→c both improve their targets")
            #expect(relaxed2 == 2)
            #expect(notRelaxed1 >= 1, "b→c does not improve c (already at cost 1)")
            #expect(notRelaxed2 >= 1)
            #expect(finished1 == 3, "finishVertex fires once per vertex")
            #expect(finished2 == 3)
            // Both composed observations must see identical event counts and attachment order.
            #expect(examined1 == examined2)
            #expect(examEdge1 == examEdge2)
            #expect(relaxed1 == relaxed2)
            #expect(notRelaxed1 == notRelaxed2)
            #expect(finished1 == finished2)
            #expect(observationOrder.enumerated().allSatisfy { index, value in value == (index % 2) + 1 })
        }

        // MARK: - ShortestPathUntil API

        /// `shortestPath(from:until:using:)` stops at the first vertex satisfying a condition.
        /// Unlike `shortestPath(from:to:)`, it doesn't need a specific target — it returns the
        /// first vertex for which the closure returns `true`.
        @Test func dijkstraShortestPathUntilCondition() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 1.0 }
            graph.addEdge(from: c, to: d) { $0.weight = 1.0 }

            // Stop at the first vertex whose label contains "C" — should find c via a→b→c
            let path = graph.shortestPath(
                from: a,
                until: { graph[$0].label.hasPrefix("C") },
                using: .dijkstra(weight: .nonnegative(.property(\.weight)))
            )
            #expect(path != nil, "Dijkstra must find path to first vertex satisfying the condition")
            #expect(path?.destination == c, "first vertex satisfying 'label starts with C' is c")
            #expect(path?.vertices.count == 3, "path a→b→c includes all 3 intermediate vertices")
        }

        /// `shortestPath(from:until:)` returns `nil` when no vertex satisfies the condition.
        @Test func dijkstraShortestPathUntilNoMatch() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }

            let path = graph.shortestPath(
                from: a,
                until: { graph[$0].label == "Z" },
                using: .dijkstra(weight: .nonnegative(.property(\.weight)))
            )
            #expect(path == nil, "shortestPath(until:) must return nil when no vertex satisfies the condition")
        }

        /// The default `shortestPath(from:until:weight:)` convenience uses Dijkstra implicitly.
        @Test func dijkstraShortestPathUntilConvenience() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b) { $0.weight = 2.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 3.0 }

            // Convenience method without explicit algorithm — uses Dijkstra by default
            let path = graph.shortestPath(from: a, until: { $0 == c }, weight: .nonnegative(.property(\.weight)))
            #expect(path != nil, "convenience shortestPath(until:weight:) must find a path")
            #expect(path?.destination == c)
            #expect(path?.vertices.count == 3, "a→b→c path includes all 3 vertices")
        }
    }
#endif
