#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    struct RouteStreamInterruptionTests {
        typealias Input = WeightedGraph<Int, UInt>
        typealias View = CancellableGraphView<Input>

        private struct Vertex: Hashable {
            let id: Int
            var compare: ((Int) -> Void)?

            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.compare?(rhs.id)
                rhs.compare?(lhs.id)
                return lhs.id == rhs.id
            }

            func hash(into hasher: inout Hasher) { hasher.combine(id) }
        }

        @Test(arguments: [false, true], [1, 2])
        func interruptedRefinement(repairing: Bool, cancelAt: Int) async throws {
            try await Task {
                typealias Network = WeightedGraph<Vertex, UInt>
                let start = Vertex(id: 0)
                let via = Vertex(id: 1)
                let end = Vertex(id: 2)
                let input = Network {
                    (start, via, 1)
                    (via, end, 10)
                    (start, end, 6)
                }
                let graph = try input.withTaskCancellation { $0 }
                var refining = false
                let goal = Vertex(id: 2) { id in
                    if refining && id == cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
                }
                // The inflated search takes the direct edge. Refinement examines the detour
                // before certifying the original route without offering another goal label.
                let estimate = Heuristic<CancellableGraphView<Network>, UInt> { vertex, _ in vertex.id == 1 ? 4 : 0 }
                let results =
                    repairing
                    ? graph.pathSolutions(from: start, to: goal, using: .araStar(weight: .value, heuristic: estimate))
                    : graph.pathSolutions(from: start, to: goal, using: .anytimeAStar(weight: .value, heuristic: estimate))
                var visits: [Int] = []
                let iterator = results.observing(.vertexExamined) { visits.append($0.id) }.makeIterator()
                let first = try #require(iterator.next())
                #expect(first.cost == 6 && !first.isOptimal)
                refining = true
                #expect(iterator.next() == nil)
                #expect(Task.isCancelled)
                #expect(visits == (cancelAt == 1 ? [0] : [0, 1]))
                #expect(iterator.next() == nil)
            }.value
        }

        @Test(arguments: [false, true], [false, true])
        func cancelledParetoComparison(typed: Bool, optedIn: Bool) async throws {
            try await Task {
                let start = Vertex(id: 0)
                let end = Vertex(id: 1)
                let input = WeightedGraph<Vertex, UInt> { (start, end, 1) }
                let goal = Vertex(id: 1) { id in
                    if id == end.id { withUnsafeCurrentTask { $0?.cancel() } }
                }
                func routes<G: IncidenceGraph>(in graph: G) -> [[UInt]] where G.VertexDescriptor == Vertex {
                    if typed {
                        let strategy = TypedMultiObjectiveDijkstra<G, UInt>.multiObjectiveDijkstra(
                            initial: 0,
                            extending: { cost, _ in cost + 1 },
                            dominates: { $0 <= $1 }
                        )
                        return graph.paretoPaths(from: start, to: goal, using: strategy).map { [$0.costs] }
                    }
                    return graph.paretoPaths(from: start, to: goal, using: .multiObjectiveDijkstra(minimizing: .unit, .unit)).map(\.costs)
                }
                let costs = try optedIn ? routes(in: input.withTaskCancellation { $0 }) : routes(in: input)
                #expect(Task.isCancelled)
                #expect(costs == (optedIn ? [] : typed ? [[1]] : [[1, 1]]))
            }.value
        }

        @Test func cancelledGoalDoesNotPublishAParetoRoute() async {
            await Task {
                let input = Input {
                    (0, 1, 1)
                    (0, 1, 2)
                }
                let completed = try? input.withTaskCancellation { graph in
                    let time = CostDefinition<View, UInt>.edge { input[$0] }
                    let fare = CostDefinition<View, UInt>.edge { 3 - input[$0] }
                    var goals = 0
                    let routes = graph.paretoPaths(from: 0, to: 1, using: .multiObjectiveDijkstra(minimizing: time, fare))
                        .observing(.vertexExamined) { vertex in
                            if vertex == 1 { goals += 1 }
                            if goals == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    let iterator = routes.makeIterator()
                    #expect(iterator.next()?.costs == [1, 2])
                    #expect(goals == 1)
                    #expect(iterator.next() == nil)
                    #expect(iterator.next() == nil)
                    #expect(goals == 2)
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test func cancellationStopsBetweenObjectives() async {
            await Task {
                let input = Input { (0, 1, 1) }
                let completed = try? input.withTaskCancellation { graph in
                    var reads = 0
                    let cost = CostDefinition<View, UInt>.edge { _ in
                        reads += 1
                        withUnsafeCurrentTask { $0?.cancel() }
                        return 1
                    }
                    let routes = graph.paretoPaths(from: 0, to: 1, using: .multiObjectiveDijkstra(minimizing: cost, cost, cost))
                    #expect(routes.makeIterator().next() == nil)
                    #expect(reads == 1)
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test func cancellationDuringDominanceStopsBeforeAnotherVisit() async {
            await Task {
                let input = Input {
                    (0, 1, 1)
                    (0, 1, 2)
                }
                let completed = try? input.withTaskCancellation { graph in
                    var events: [Int] = []
                    let routes = graph.paretoPaths(
                        from: 0,
                        to: 1,
                        using: .multiObjectiveDijkstra(
                            initial: UInt.zero,
                            extending: { $0 + input[$1] },
                            dominates: { _, _ in
                                withUnsafeCurrentTask { $0?.cancel() }
                                return false
                            }
                        )
                    ).observing(.vertexExamined) { events.append($0) }
                    #expect(routes.map(\.costs) == [1])
                    #expect(events == [0, 1])
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test(arguments: [false, true], [false, true])
        func cancellationPreventsTheNextEstimate(repairing: Bool, beforeFirstRequest: Bool) async {
            await Task {
                let input = Input { (0, 1, 1) }
                let completed = try? input.withTaskCancellation { graph in
                    var estimates: [Int] = []
                    let heuristic = Heuristic<View, UInt> { vertex, _ in
                        estimates.append(vertex)
                        return 0
                    }
                    let cost = CostDefinition<View, UInt>.edge { _ in
                        withUnsafeCurrentTask { $0?.cancel() }
                        return 1
                    }
                    let results =
                        repairing
                        ? graph.pathSolutions(from: 0, to: 1, using: .araStar(weight: cost, heuristic: heuristic))
                        : graph.pathSolutions(from: 0, to: 1, using: .anytimeAStar(weight: cost, heuristic: heuristic))
                    let iterator = results.makeIterator()
                    if beforeFirstRequest { withUnsafeCurrentTask { $0?.cancel() } }
                    #expect(iterator.next() == nil)
                    #expect(estimates == (beforeFirstRequest ? [] : [0]))
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test func ordinaryGraphsKeepSearchingInACancelledTask() async {
            await Task {
                let input = Input { (0, 1, 1) }
                withUnsafeCurrentTask { $0?.cancel() }
                let routes = input.paretoPaths(from: 0, to: 1, using: .multiObjectiveDijkstra(minimizing: .value, .value))
                #expect(routes.map(\.costs) == [[1, 1]])
                let solutions = input.pathSolutions(from: 0, to: 1, using: .araStar(weight: .value, heuristic: .uniform(0)))
                #expect(solutions.map(\.cost) == [1])
            }.value
        }
    }
#endif
