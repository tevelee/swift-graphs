#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    struct RouteStreamInterruptionTests {
        typealias Input = WeightedGraph<Int, UInt>
        typealias View = CancellableGraphView<Input>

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
