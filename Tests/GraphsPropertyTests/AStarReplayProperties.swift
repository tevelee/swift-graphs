#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import GraphChecks
    import Graphs
    import PropertyBased
    import Testing

    @Suite(.replaySeed)
    struct AStarReplayProperties {
        @Test func reopenedLabelsPropagateAcrossSinglePassRows() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 12, weights: 0 ... 14)) { extra in
                // Give each graph a detour that can improve an already expanded vertex.
                // Extra edges can change both the optimal route and the order of expansions.
                var spec = extra
                spec.vertexCount = max(4, spec.vertexCount)
                spec.arcs += [
                    Arc(source: 0, target: 1, weight: 8),
                    Arc(source: 0, target: 2, weight: 0),
                    Arc(source: 0, target: 3, weight: 12),
                    Arc(source: 2, target: 1, weight: 2),
                    Arc(source: 1, target: 3, weight: 8),
                ]
                let expected = spec.distances(from: 0)[3]!
                let remaining = UInt(spec.distances(from: 2)[3]!)
                let estimate = Heuristic<SinglePassGraph, UInt> { vertex, _ in vertex == 2 ? remaining : 0 }
                let weight = CostDefinition<SinglePassGraph, UInt>.edge { UInt(spec.arcs[$0].weight) }
                func cost(_ path: GraphPath<Int, Int>) -> Double? {
                    let route = Route(source: path.source, destination: path.destination, vertices: path.vertices, edges: path.edges)
                    return try? spec.walkCost(route, from: 0, to: 3)
                }

                let graph = SinglePassGraph(spec)
                let path = graph.shortestPath(from: 0, to: 3, using: .aStar(weight: weight, heuristic: estimate))
                #expect(path.flatMap(cost) == Double(expected))
                #expect(!graph.reopened)

                #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
                    // Bounding the only nonzero estimate by every outgoing cost ensures consistency for ARA*.
                    let minimum = spec.arcs.filter { $0.source == 2 }.map(\.weight).min()!
                    let consistent = Heuristic<SinglePassGraph, UInt> { vertex, _ in vertex == 2 ? UInt(minimum) : 0 }
                    for repairing in [false, true] {
                        let input = SinglePassGraph(spec)
                        let results =
                            repairing
                            ? input.pathSolutions(from: 0, to: 3, using: .araStar(weight: weight, heuristic: consistent, initialInflation: 5))
                            : input.pathSolutions(from: 0, to: 3, using: .anytimeAStar(weight: weight, heuristic: estimate, initialInflation: 7))
                        let solutions = Array(results)
                        #expect(!input.reopened)
                        #expect(solutions.last?.isOptimal == true)
                        #expect(solutions.last?.cost == UInt(expected))
                        for solution in solutions {
                            #expect(cost(solution.path) == Double(solution.cost))
                            #expect(solution.cost <= UInt(solution.bound * expected))
                        }
                    }
                #endif
            }
        }
    }
#endif
