#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct AStarReplayTests {
        // The first expansion of 1 offers a path costing 16. Reopening 1 via 2
        // must improve that to 10, beating the direct edge costing 12.
        private final class Input: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let edges = [(0, 1), (0, 2), (0, 3), (2, 1), (1, 3)]
            let costs: [UInt] = [8, 0, 12, 2, 8]
            var opened: [Int] = []
            var priced: [Int] = []

            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { opened.append(vertex) }
                guard !opened.contains(vertex) else { return [] }
                return edges.indices.filter { edges[$0].0 == vertex }
            }

            func source(of edge: Int) -> Int? { edges[edge].0 }
            func destination(of edge: Int) -> Int? { edges[edge].1 }

            var weight: CostDefinition<Input, UInt> {
                .edge { edge in
                    self.priced.append(edge)
                    return self.costs[edge]
                }
            }
        }

        @Test func reopenedVertexImprovesTheGoal() {
            let input = Input()
            let estimate = Heuristic<Input, UInt> { vertex, _ in vertex == 2 ? 10 : 0 }
            var expanded: [Int] = []
            let path = input.shortestPath(
                from: 0,
                to: 3,
                using: .aStar(weight: input.weight, heuristic: estimate).observing(.vertexExamined) { expanded.append($0) }
            )
            #expect(path?.edges == [1, 3, 4])
            #expect(expanded == [0, 1, 2, 1, 3])
            #expect(input.opened == [0, 1, 2, 3])
            #expect(input.priced == [0, 1, 2, 4, 3, 4])
        }

        @Test func cancellationOnTheReplayedEdgeStopsBeforeRepricingIt() async {
            await Task {
                let input = Input()
                let completed: Void? = try? input.withTaskCancellation { graph in
                    let weight = graph.costFromBase(input.weight)
                    let estimate = Heuristic<CancellableGraphView<Input>, UInt> { vertex, _ in vertex == 2 ? 10 : 0 }
                    var examined: [Int] = []
                    let path = graph.shortestPath(
                        from: 0,
                        to: 3,
                        using: .aStar(weight: weight, heuristic: estimate).observing(.edgeExamined) { edge in
                            if examined.contains(edge) { withUnsafeCurrentTask { $0?.cancel() } }
                            examined.append(edge)
                        }
                    )
                    #expect(path == nil)
                    #expect(examined == [0, 1, 2, 4, 3, 4])
                }
                #expect(completed == nil)
                #expect(input.priced == [0, 1, 2, 4, 3])
                #expect(input.opened == [0, 1, 2])
            }.value
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
            @Test(arguments: [false, true])
            func refinementProvesTheCheaperPath(repairing: Bool) throws {
                let input = Input()
                // This estimate is consistent. Inflation alone makes 1 expand before 2.
                let estimate = Heuristic<Input, UInt> { vertex, _ in vertex == 2 ? 2 : 0 }
                let results =
                    repairing
                    ? input.pathSolutions(from: 0, to: 3, using: .araStar(weight: input.weight, heuristic: estimate, initialInflation: 7))
                    : input.pathSolutions(from: 0, to: 3, using: .anytimeAStar(weight: input.weight, heuristic: estimate, initialInflation: 7))
                let iterator = results.makeIterator()
                #expect(input.opened.isEmpty)
                let first = try #require(iterator.next())
                #expect(first.cost == 12 && !first.isOptimal && first.path.edges == [2])
                #expect(input.opened == [0, 1])
                let final = try #require(iterator.next())
                #expect(final.cost == 10 && final.isOptimal && final.path.edges == [1, 3, 4])
                #expect(iterator.next() == nil)
                #expect(input.opened == [0, 1, 2])
                #expect(input.priced == [0, 1, 2, 4, 3, 4])
            }
        #endif
    }
#endif
