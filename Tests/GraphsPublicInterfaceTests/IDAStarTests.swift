#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing
    @Test func iterativeDeepeningHandlesZeroCyclesAndOverflow() {
        let graph = WeightedGraph<Int, UInt8> {
            (0, 1, 0)
            (1, 0, 0)
            (1, 2, 255)
            (2, 3, 1)
            (0, 4, 3)
            (4, 3, 2)
            (0, 3, 8)
        }
        var contourStarts = 0
        let path = graph.shortestPath(
            from: 0,
            until: { $0 == 3 },
            using: .idaStar(weight: .value, heuristic: .uniform(0)).observing(.vertexExamined) { if $0 == 0 { contourStarts += 1 } }
        )
        #expect(path?.vertices == [0, 4, 3])
        #expect(contourStarts == 3)
        #expect(graph.shortestPath(from: 2, to: 4, using: .idaStar(weight: .value, heuristic: .uniform(0))) == nil)
        #expect(graph.shortestPath(from: 0, to: 0, using: .idaStar(weight: .value, heuristic: .uniform(0)))?.edges.isEmpty == true)
    }

    @Test func iterativeDeepeningBacktracksBeforeStartingTheNextContour() {
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            switch vertex {
                case 0: return [1, 2]
                case 1: return [0]
                case 2: return [3]
                default: return []
            }
        }
        var visits: [Int] = []
        let path = graph.shortestPath(
            from: 0,
            to: 3,
            using: .idaStar(weight: .unit, heuristic: .uniform(0)).observing(.vertexExamined) { visits.append($0) }
        )
        #expect(visits == [0, 0, 1, 2, 0, 1, 2, 3])
        #expect(path?.vertices == [0, 2, 3])
        #expect(path?.edges.map(\.destination) == [2, 3])
    }

    @Test func memoizedInputSuppliesSinglePassEdgesAcrossCostLimits() {
        var opened: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            defer { opened.append(vertex) }
            guard !opened.contains(vertex), vertex < 2 else { return [] }
            return [vertex + 1]
        }.memoized()
        var visits: [Int] = []
        let path = graph.shortestPath(
            from: 0,
            to: 2,
            using: .idaStar(weight: .unit, heuristic: .uniform(0)).observing(.vertexExamined) { visits.append($0) }
        )
        #expect(path?.vertices == [0, 1, 2])
        #expect(visits == [0, 0, 1, 0, 1, 2])
        #expect(opened == [0, 1])
    }

    @Test func iterativeDeepeningCancellationIsOptIn() async {
        await Task {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            withUnsafeCurrentTask { $0?.cancel() }
            let path = graph.shortestPath(from: 0, to: 2, using: .idaStar(weight: .unit, heuristic: .uniform(0)))
            #expect(path?.vertices == [0, 1, 2])
        }.value
    }

    @Test(arguments: [0, 1, 2])
    func iterativeDeepeningStopsAtCancellation(goal: Int) async {
        // A zero-cost chain keeps all visits in a single contour.
        var calls: [String] = []
        for vertex in 0 ... goal {
            if vertex > 0 { calls.append("weight") }
            calls += ["estimate \(vertex)", "visit \(vertex)", "goal \(vertex)"]
            if vertex < goal { calls.append("row \(vertex)") }
        }
        for limit in 0 ... calls.count {
            let actual = await Task {
                var trace: [String] = []
                func record(_ call: String) {
                    trace.append(call)
                    if trace.count == limit { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
                    record("row \(vertex)")
                    return [vertex + 1]
                }
                #expect(throws: CancellationError.self) {
                    try graph.withTaskCancellation { view in
                        if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                        let path = view.shortestPath(
                            from: 0,
                            until: {
                                record("goal \($0)")
                                return $0 == goal
                            },
                            using: .idaStar(
                                weight: .edge { _ in
                                    record("weight")
                                    return UInt.zero
                                },
                                heuristic: .init { vertex, _ in
                                    record("estimate \(vertex)")
                                    return 0
                                }
                            ).observing(.vertexExamined) { record("visit \($0)") }
                        )
                        #expect(path == nil)
                    }
                }
                return trace
            }.value
            #expect(actual == Array(calls.prefix(limit)))
        }
    }
#endif
