#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct WeightedVisitInterruptionTests {
        typealias Input = WeightedGraph<Int, UInt>
        typealias View = CancellableGraphView<Input>

        enum Strategy: CaseIterable {
            case dijkstra, uniform, star
        }

        enum Stop: CaseIterable {
            case vertex, edge, traversal, weight, relaxed, finished
        }

        @Test(arguments: Strategy.allCases, Stop.allCases)
        func interruptedVisitIsNotPublished(strategy: Strategy, stop: Stop) async {
            await Task {
                let input = Input { (0, 1, 1) }
                let completed = try? input.withTaskCancellation { graph in
                    var steps: [Stop] = []
                    func visit(_ step: Stop) {
                        steps.append(step)
                        if step == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    let weight = CostDefinition<View, UInt>.edge { _ in
                        visit(.weight)
                        return 1
                    }
                    let allows: (Int, Int) -> Bool = { _, _ in
                        visit(.traversal)
                        return true
                    }
                    func record(_ event: DijkstraSearch<View, UInt>.Event) {
                        switch event {
                            case .vertexExamined: visit(.vertex)
                            case .edgeExamined: visit(.edge)
                            case .edgeRelaxed: visit(.relaxed)
                            case .vertexFinished: visit(.finished)
                            case .edgeNotRelaxed: Issue.record("Unexpected rejection")
                        }
                    }
                    let vertices: [Int]
                    switch strategy {
                        case .dijkstra:
                            let search = graph.search(from: 0, using: .dijkstra(weight: weight).allowingTraversal(allows))
                            vertices = search.observing(record).map(\.currentVertex)
                        case .uniform:
                            let search = graph.search(from: 0, using: .uniformCostSearch(weight: weight).allowingTraversal(allows))
                            vertices = search.observing(record).map(\.currentVertex)
                        case .star:
                            let search = graph.search(from: 0, using: .aStar(weight: weight, heuristic: .uniform(0)).allowingTraversal(allows))
                            vertices = search.observing { event in
                                switch event {
                                    case .vertexExamined: visit(.vertex)
                                    case .edgeExamined: visit(.edge)
                                    case .edgeRelaxed: visit(.relaxed)
                                    case .vertexFinished: visit(.finished)
                                    case .edgeNotRelaxed: Issue.record("Unexpected rejection")
                                }
                            }.map(\.currentVertex)
                    }
                    #expect(vertices.isEmpty)
                    #expect(steps.last == stop)
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test func cancelledHeuristicNeverComputesAPriority() async {
            await Task {
                let input = Input { (0, 1, 1) }
                let completed = try? input.withTaskCancellation { graph in
                    var estimates: [Int] = []
                    let heuristic = Heuristic<View, UInt> { vertex, _ in
                        estimates.append(vertex)
                        if vertex == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                        return 0
                    }
                    let search = graph.search(
                        from: 0,
                        using: .aStar(weight: .uniform(UInt(1)), heuristic: heuristic) { cost, estimate in
                            #expect(!Task.isCancelled)
                            return cost + estimate
                        }
                    )
                    #expect(search.map(\.currentVertex).isEmpty)
                    #expect(estimates == [0, 1])
                    return true
                }
                #expect(completed == nil)
            }.value
        }
    }
#endif
