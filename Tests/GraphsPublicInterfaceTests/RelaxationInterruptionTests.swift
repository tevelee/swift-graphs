#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct RelaxationInterruptionTests {
        struct Road: BidirectionalGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            func outgoingEdges(of vertex: Int) -> [Int] {
                #expect(!Task.isCancelled)
                return vertex == 0 ? [0] : []
            }
            func incomingEdges(of vertex: Int) -> [Int] {
                #expect(!Task.isCancelled)
                return vertex == 1 ? [0] : []
            }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? {
                #expect(!Task.isCancelled)
                return 1
            }
        }

        struct CancellingDistances: MutablePropertyMap {
            var entries: [Int: UInt] = [:]
            subscript(vertex: Int) -> UInt? {
                get { entries[vertex] }
                set {
                    entries[vertex] = newValue
                    if vertex == 1, newValue != nil { withUnsafeCurrentTask { $0?.cancel() } }
                }
            }
        }

        @Test func aCancelledMapWriteIsStillRolledBack() async {
            await Task {
                let completed = try? Road().withTaskCancellation { graph in
                    var distances = CancellingDistances()
                    let complete = graph.shortestDistances(
                        from: 0,
                        storingIn: &distances,
                        using: .dijkstra(weight: .uniform(UInt(1))).observing(.edgeRelaxed) { _ in
                            Issue.record("The map cancelled before the relaxation event")
                        }
                    )
                    #expect(!complete)
                    #expect(distances.entries == [0: 0])
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        enum Stop: CaseIterable {
            case vertex, edge, cost, relaxed
        }

        @Test(arguments: Stop.allCases)
        func eagerSearchStopsAtTheCancellingCallback(stop: Stop) async {
            await Task {
                let completed = try? Road().withTaskCancellation { graph in
                    var calls: [Stop] = []
                    func visit(_ step: Stop) {
                        calls.append(step)
                        if step == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    let weight = CostDefinition<CancellableGraphView<Road>, UInt>.edge { _ in
                        visit(.cost)
                        return 1
                    }
                    var distances = DictionaryPropertyMap<Int, UInt?>(defaultValue: nil)
                    let complete = graph.shortestDistances(
                        from: 0,
                        storingIn: &distances,
                        using: .dijkstra(weight: weight).observing { event in
                            switch event {
                                case .vertexExamined: visit(.vertex)
                                case .edgeExamined: visit(.edge)
                                case .edgeRelaxed: visit(.relaxed)
                                default: Issue.record("Unexpected event after cancellation")
                            }
                        }
                    )
                    #expect(!complete)
                    #expect(calls.last == stop)
                    #expect(distances[0] == 0)
                    #expect(distances[1] == nil)
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test(arguments: [false, true])
        func boundedSearchLeavesTheMapUntouchedWhenAlreadyCancelled(binary: Bool) async {
            struct Distances: MutablePropertyMap {
                var entries: [Int: Int] = [:]
                var writes: [Int?] = []
                subscript(vertex: Int) -> Int? {
                    get { entries[vertex] }
                    set {
                        writes.append(newValue)
                        entries[vertex] = newValue
                    }
                }
            }

            await Task {
                let completed = try? Road().withTaskCancellation { graph in
                    let strategy: Dial<CancellableGraphView<Road>> =
                        binary ? .zeroOneBFS(weight: .uniform(1)) : .dial(maximumEdgeWeight: 1, weight: .uniform(1))
                    var distances = Distances()
                    withUnsafeCurrentTask { $0?.cancel() }
                    let complete = graph.shortestDistances(from: 0, storingIn: &distances, using: strategy)
                    #expect(!complete)
                    #expect(distances.writes.isEmpty)
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test(arguments: [false, true], [0, 1])
        func boundedCancellationDuringLabelValidationClearsThePendingDistance(binary: Bool, target: Int) async {
            struct CancellingRead: MutablePropertyMap {
                let target: Int
                var entries: [Int: Int] = [:]
                subscript(vertex: Int) -> Int? {
                    get {
                        if vertex == target, entries[vertex] != nil { withUnsafeCurrentTask { $0?.cancel() } }
                        return entries[vertex]
                    }
                    set { entries[vertex] = newValue }
                }
            }

            await Task {
                let completed = try? Road().withTaskCancellation { graph in
                    let strategy: Dial<CancellableGraphView<Road>> =
                        binary ? .zeroOneBFS(weight: .uniform(1)) : .dial(maximumEdgeWeight: 1, weight: .uniform(1))
                    var distances = CancellingRead(target: target)
                    var visits: [Int] = []
                    let complete = graph.shortestDistances(
                        from: 0,
                        storingIn: &distances,
                        using: strategy.observing(.vertexExamined) { visits.append($0) }
                    )
                    #expect(!complete)
                    #expect(visits == (target == 0 ? [] : [0]))
                    #expect(distances.entries == (target == 0 ? [:] : [0: 0]))
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test(arguments: [false, true])
        func boundedSearchStopsBeforeOpeningTheRow(binary: Bool) async {
            await Task {
                let completed = try? Road().withTaskCancellation { graph in
                    let strategy: Dial<CancellableGraphView<Road>> =
                        binary ? .zeroOneBFS(weight: .uniform(1)) : .dial(maximumEdgeWeight: 1, weight: .uniform(1))
                    var distances = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
                    let complete = graph.shortestDistances(
                        from: 0,
                        storingIn: &distances,
                        using: strategy.observing(.vertexExamined) { _ in withUnsafeCurrentTask { $0?.cancel() } }
                    )
                    #expect(!complete)
                    #expect(distances[0] == 0)
                    #expect(distances[1] == nil)
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test(arguments: [false, true], [0, 1])
        func boundedGoalChecksTheCurrentTask(binary: Bool, target: Int) async {
            await Task {
                let completed = try? Road().withTaskCancellation { graph in
                    let strategy: Dial<CancellableGraphView<Road>> =
                        binary ? .zeroOneBFS(weight: .uniform(1)) : .dial(maximumEdgeWeight: 1, weight: .uniform(1))
                    var checks: [Int] = []
                    let distance = graph.shortestDistance(
                        from: 0,
                        until: { vertex in
                            checks.append(vertex)
                            guard vertex == target else { return false }
                            withUnsafeCurrentTask { $0?.cancel() }
                            return true
                        },
                        using: strategy
                    )
                    #expect(distance == nil)
                    #expect(checks == Array(0 ... target))
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test func tiedRoutesStopBeforeReadingTheCancelledWeight() async {
            await Task {
                let completed = try? Road().withTaskCancellation { graph in
                    var reads = 0
                    let cost = CostDefinition<CancellableGraphView<Road>, UInt>.edge { _ in
                        reads += 1
                        return 1
                    }
                    var stopped = false
                    let paths = graph.allShortestPaths(
                        from: 0,
                        to: 1,
                        using: .backtrackingDijkstra(weight: cost).observing { event in
                            #expect(!stopped)
                            if case .edgeExamined = event {
                                stopped = true
                                withUnsafeCurrentTask { $0?.cancel() }
                            }
                        }
                    )
                    #expect(paths.isEmpty)
                    #expect(stopped && reads == 0)
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test(arguments: [false, true])
        func cancellationBeforeOpeningARow(bidirectional: Bool) async {
            await Task {
                let completed = try? Road().withTaskCancellation { graph in
                    let stop: (Int) -> Void = { _ in withUnsafeCurrentTask { $0?.cancel() } }
                    if bidirectional {
                        let path = graph.shortestPath(from: 0, to: 1, using: .bidirectionalBFS().observing(.vertexExamined, stop))
                        #expect(path == nil)
                    } else {
                        let path = graph.shortestPath(from: 0, to: 0, using: .minimax(weight: .uniform(1)).observing(.vertexExamined, stop))
                        #expect(path == nil)
                    }
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
            @Test(arguments: [false, true])
            func interruptedArrivalDoesNotSettleTheNextStop(cancelInService: Bool) async {
                struct Time: Comparable {
                    let minute: Int

                    static func == (lhs: Self, rhs: Self) -> Bool {
                        if lhs.minute == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                        return lhs.minute == rhs.minute
                    }

                    static func < (lhs: Self, rhs: Self) -> Bool {
                        #expect(!Task.isCancelled, "The service cancelled before the clock check")
                        return lhs.minute < rhs.minute
                    }
                }

                await Task {
                    var settled: [Int] = []
                    let completed = try? Road().withTaskCancellation { graph in
                        let trip = graph.earliestArrival(
                            from: 0,
                            to: 1,
                            using: .timeDependentDijkstra(departingAt: Time(minute: 0)) { _, _ in
                                if cancelInService { withUnsafeCurrentTask { $0?.cancel() } }
                                return Time(minute: 1)
                            }
                            .observing(.vertexExamined) { settled.append($0) }
                        )
                        #expect(trip == nil)
                        return true
                    }
                    #expect(completed == nil)
                    #expect(settled == [0])
                }.value
            }

            @Test(arguments: [false, true])
            func cancelledTimetableDoesNotCheckAnotherStop(cancelAtGoal: Bool) async {
                await Task {
                    let completed = try? Road().withTaskCancellation { graph in
                        var checks = 0
                        let path = graph.shortestPath(
                            from: 0,
                            until: { _ in
                                checks += 1
                                if cancelAtGoal { withUnsafeCurrentTask { $0?.cancel() } }
                                return false
                            },
                            using: .timeDependentDijkstra(departingAt: 0) { _, time in time + 1 }
                                .observing(.vertexExamined) { _ in
                                    if !cancelAtGoal { withUnsafeCurrentTask { $0?.cancel() } }
                                }
                        )
                        #expect(path == nil)
                        #expect(checks == (cancelAtGoal ? 1 : 0))
                        return true
                    }
                    #expect(completed == nil)
                }.value
            }
        #endif
    }
#endif
