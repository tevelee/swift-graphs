import Graphs
import Testing

struct TraversalRuleCancellationTests {
    enum Strategy: CaseIterable, Sendable {
        case endpoints, candidate, visits, depthFirst, iterative
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            case dijkstra, uniformCost, aStar
        #endif
    }

    @Test(arguments: Strategy.allCases, [false, true])
    func cancellingAnAcceptedStepStopsBeforeTheNextRule(strategy: Strategy, optedIn: Bool) async {
        await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            var calls: [String] = []
            func cancel(_: Int, _: Int) -> Bool {
                calls.append("cancel")
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
            func later(_: Int, _: Int) -> Bool {
                calls.append("later")
                return true
            }

            func run<G: IncidenceGraph>(_ input: G) where G.VertexDescriptor == Int {
                switch strategy {
                    case .endpoints:
                        _ = input.shortestDistance(from: 0, to: 1, using: .bfs().allowing(cancel).allowing(later))
                    case .candidate:
                        let search = input.searchStrategy(.bfs().allowing(cancel).allowingTraversal { later($0.from, $0.to) })
                        _ = Array(input.search(from: 0, using: search))
                    case .visits:
                        let visits = input.search(from: 0, using: .bfs().allowing(cancel)).allowingTraversal { later($0.from, $0.to) }
                        _ = Array(visits)
                    case .depthFirst:
                        _ = input.traverse(from: 0, using: .dfs().allowing(cancel).allowing(later))
                    case .iterative:
                        _ = input.traverse(from: 0, using: .iterativelyDeepeningDFS(maxDepth: 1).allowing(cancel).allowing(later))
                    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                        case .dijkstra:
                            _ = input.shortestDistance(from: 0, to: 1, using: .dijkstra(weight: .unit).allowing(cancel).allowing(later))
                        case .uniformCost:
                            _ = input.shortestDistance(from: 0, to: 1, using: .uniformCostSearch(weight: .unit).allowing(cancel).allowing(later))
                        case .aStar:
                            _ = Array(input.search(from: 0, using: .aStar(weight: .unit, heuristic: .uniform(0)).allowing(cancel).allowing(later)))
                    #endif
                }
            }

            if optedIn {
                #expect(throws: CancellationError.self) { try graph.withTaskCancellation { run($0) } }
            } else {
                run(graph)
            }
            #expect(Task.isCancelled)
            #expect(calls == (optedIn ? ["cancel"] : ["cancel", "later"]))
        }.value
    }
}
