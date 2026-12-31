#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct RelaxationObservationTests {
        @Test func johnsonReportsEachInputAndTheReducedCostsBeforeStartingRows() {
            let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2)])
            var vertices: [Int] = []
            var examined: [SimpleEdge<Int>] = []
            var reweighted: [SimpleEdge<Int>] = []
            var costs: [Int] = []
            var started: [Int] = []
            var completed: [Int] = []
            let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, Int>.edge { edge in
                edge.destination == 1 ? -2 : 3
            }
            let result = graph.shortestPathsForAllPairs(
                using: .johnson(weight: weight).observing { event in
                    switch event {
                        case .vertexExamined(let vertex): vertices.append(vertex)
                        case .edgeExamined(let edge): examined.append(edge)
                        case .edgeReweighted(let value):
                            reweighted.append(value.edge)
                            costs.append(value.weight)
                        case .dijkstraStarted(let source):
                            #expect(costs == [0, 3, 1])
                            started.append(source)
                        case .dijkstraCompleted(let source): completed.append(source)
                        case .negativeCycleDetected: Issue.record("A DAG cannot have a negative cycle")
                    }
                }
            )
            #expect(vertices == [0, 1, 2])
            #expect(examined == graph.edges())
            #expect(reweighted == examined)
            #expect(started == vertices && completed == vertices)
            #expect(result.distance(from: 0, to: 2) == .finite(1))
        }

        @Test func unrepresentableReducedWeightStaysWide() {
            let graph = InlineGraph(edges: [(0, 2), (1, 2)])
            var reported: [Int8] = []
            let result = graph.shortestPathsForAllPairs(
                using: .johnson(weight: .edge { $0.source == 0 ? Int8.min : Int8.max }).observing { event in
                    if case .edgeReweighted(let value) = event { reported.append(value.weight) }
                }
            )
            #expect(reported == [0])
            #expect(result.distance(from: 1, to: 2) == .finite(.max))
        }

        @Test func aNegativeCycleEndsPreprocessingBeforeReweighting() {
            let graph = InlineGraph(edges: [(0, 1), (2, 3), (3, 2)])
            var detected = 0
            let result = graph.shortestPathsForAllPairs(
                using: .johnson(weight: .uniform(-1)).observing { event in
                    switch event {
                        case .negativeCycleDetected: detected += 1
                        case .edgeReweighted, .dijkstraStarted, .dijkstraCompleted:
                            Issue.record("A negative cycle prevents reweighting and row searches")
                        default: break
                    }
                }
            )
            #expect(detected == 1 && result.distances.isEmpty)
        }

        enum Method: CaseIterable, Sendable {
            case bellmanFord, johnson
        }

        // Treat each cost lookup and each event as a possible cancellation boundary.
        private static func run<G: IncidenceGraph<Int, SimpleEdge<Int>> & VertexListGraph & EdgeListGraph>(
            _ method: Method,
            in graph: G,
            step: @escaping () -> Void
        ) -> Cost<Int>? {
            let weight = CostDefinition<G, Int>.edge { _ in
                step()
                return 1
            }
            switch method {
                case .bellmanFord:
                    let row = graph.shortestPaths(from: 0, using: .bellmanFord(weight: weight).observing { _ in step() })
                    return row.distance(to: 2)
                case .johnson:
                    let table = graph.shortestPathsForAllPairs(using: .johnson(weight: weight).observing { _ in step() })
                    return table.distance(from: 0, to: 2)
            }
        }

        @Test(arguments: Method.allCases)
        func cancellationStopsBeforeTheNextCallback(_ method: Method) async {
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
            var count = 0
            let distance = Self.run(method, in: graph) { count += 1 }
            #expect(distance == .finite(2) && count > 0)
            for stop in 0 ..< count {
                await Task {
                    var steps = 0
                    let result = try? graph.withTaskCancellation { view in
                        Self.run(method, in: view) {
                            steps += 1
                            if steps == stop + 1 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    }
                    #expect(result == nil)
                    #expect(steps == stop + 1, "cancelled at callback \(stop + 1)")
                }.value
            }
        }
    }
#endif
