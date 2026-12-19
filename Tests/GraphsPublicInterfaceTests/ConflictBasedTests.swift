#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing
    @Test func agentsCannotSwapOrDisappearAtTheirGoals() throws {
        let square = InlineGraph(edges: [(0, 1), (1, 0), (1, 2), (2, 3), (3, 0), (0, 3), (3, 2), (2, 1)])
        let trip = [(from: 0, to: 1), (from: 1, to: 0)]
        let routes = try #require(square.agentSchedules(for: trip, using: .conflictBasedSearch(maximumSteps: 3)))
        #expect(routes.map { $0.count - 1 }.sorted() == [1, 3])
        #expect(square.agentSchedules(for: trip, using: .conflictBasedSearch(maximumSteps: 2)) == nil)
        let corridor = InlineGraph(edges: [(0, 1), (1, 2), (3, 1), (1, 4)])
        let waiting = try #require(corridor.agentSchedules(for: [(0, 2), (3, 4)], using: .conflictBasedSearch(maximumSteps: 3)))
        #expect(waiting.map(\.count).sorted() == [3, 4])
        #expect(corridor.agentSchedules(for: [(0, 1), (3, 2)], using: .conflictBasedSearch(maximumSteps: 2)) == [[0, 0, 1], [3, 1, 2]])
        #expect(corridor.agentSchedules(for: [(0, 1), (3, 1)], using: .conflictBasedSearch(maximumSteps: 3)) == nil)
        #expect(corridor.agentSchedules(for: [(0, 0)], using: .conflictBasedSearch(maximumSteps: 0)) == [[0]])
        #expect(corridor.agentSchedules(for: [], using: .conflictBasedSearch(maximumSteps: 0))?.isEmpty == true)
    }

    @Test func cancelledSchedulesStopBeforeTheNextRuleOrWait() async {
        func schedule(stoppingAt stop: Int) async -> (calls: [String], routes: [[Int]]?) {
            await Task {
                var calls: [String] = []
                func record(_ event: String) {
                    calls.append(event)
                    if calls.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
                    record("row \(v)")
                    return [[2], [2], [3, 4], [], []][v]
                }
                var routes: [[Int]]?
                do {
                    try graph.withTaskCancellation { view in
                        routes = view.agentSchedules(
                            for: [(0, 3), (1, 4)],
                            using: .conflictBasedSearch(maximumSteps: 3)
                                .allowingMove { _, _, _, _ in
                                    record("first rule")
                                    return true
                                }
                                .allowingMove { _, from, to, _ in
                                    record(from == to ? "wait" : "move")
                                    return true
                                }
                                .observing { _ in record("plan") }
                        )
                    }
                    #expect(stop > calls.count)
                } catch is CancellationError {
                    #expect(stop == calls.count)
                } catch {
                    Issue.record(error)
                }
                return (calls, routes)
            }.value
        }

        let control = await schedule(stoppingAt: .max)
        #expect(control.routes?.map(\.count).sorted() == [3, 4])
        for index in control.calls.indices {
            let interrupted = await schedule(stoppingAt: index + 1)
            #expect(interrupted.routes == nil)
            #expect(interrupted.calls == Array(control.calls[...index]))
        }
    }

    @Test func waitingAndReplanningUseTheOriginalMoves() {
        var opened: Set<Int> = []
        let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
            guard opened.insert(v).inserted else {
                Issue.record("Reopened outgoing edges at \(v)")
                return []
            }
            return [[2], [2], [3, 4], [], []][v]
        }
        let routes = graph.agentSchedules(
            for: [(0, 3), (1, 4)],
            using: .conflictBasedSearch(maximumSteps: 3).allowingMove { agent, from, to, tick in
                agent != 0 || tick != 1 || from != to
            }
        )
        #expect(routes == [[0, 2, 3], [1, 1, 2, 4]])
    }

    @Test func waitingCanMakeAnInitiallyForbiddenMoveLegal() {
        var reads: [Int] = []
        let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
            reads.append(v)
            return reads.count == 1 ? [1] : []
        }
        let routes = graph.agentSchedules(
            for: [(0, 1)],
            using: .conflictBasedSearch(maximumSteps: 2).allowingMove { _, _, to, tick in
                tick != 1 || to == 0
            }
        )
        #expect(routes == [[0, 0, 1]])
        #expect(reads == [0])
    }
#endif
