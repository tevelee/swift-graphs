#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    @Test func cancellingAfterAnImprovementKeepsOnlySettledVertices() async {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (0, 2, 0)
            (2, 1, 0)
            (1, 3, 1)
        }
        // When 3 is offered, the original entry for 1 can still be queued.
        // Its distance is already final. Only 3 should be removed.
        for mode in 0 ..< 3 {
            await Task {
                _ = try? graph.withTaskCancellation { view in
                    var distances = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
                    func stop(_ event: EdgeRelaxation<WeightedGraph<Int, Int>.EdgeDescriptor, Int>) {
                        if graph.destination(of: event.edge) == 3 { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    let complete: Bool
                    switch mode {
                        case 0:
                            complete = view.shortestDistances(
                                from: 0,
                                storingIn: &distances,
                                using: .dijkstra(weight: .nonnegative(.value)).observing(.edgeRelaxed, stop)
                            )
                        case 1:
                            complete = view.shortestDistances(
                                from: 0,
                                storingIn: &distances,
                                using: .dial(maximumEdgeWeight: 1, weight: .value).observing(.edgeRelaxed, stop)
                            )
                        default:
                            complete = view.shortestDistances(
                                from: 0,
                                storingIn: &distances,
                                using: .zeroOneBFS(weight: .value).observing(.edgeRelaxed, stop)
                            )
                    }
                    #expect(!complete)
                    #expect([distances[0], distances[1], distances[2], distances[3]] == [0, 0, 0, nil])
                }
                #expect(Task.isCancelled)
            }.value
        }
    }
#endif
