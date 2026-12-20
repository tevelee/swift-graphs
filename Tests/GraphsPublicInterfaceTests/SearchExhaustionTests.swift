import Graphs
import Testing

struct SearchExhaustionTests {
    enum Strategy: CaseIterable {
        case breadthFirst, depthFirst, preorder, postorder, iterative
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            case dijkstra, uniform, informed, dial, binary
        #endif
    }

    @MainActor
    @Test(arguments: Strategy.allCases, [false, true])
    func interruptedSearchStaysFinished(_ strategy: Strategy, started: Bool) async throws {
        let input = InlineGraph(edges: [(0, 1), (0, 2), (1, 3)])
        let graph = try input.withTaskCancellation { $0 }

        func check<S: Sequence>(_ visits: S) async {
            var iterator = visits.makeIterator()
            if started { #expect(iterator.next() != nil) }
            await Task { @MainActor in
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(iterator.next() == nil)
            }.value

            // The parent task is still active. Only a fresh iterator may start another search.
            #expect(iterator.next() == nil)
            #expect(Array(visits).count == 4)
        }

        switch strategy {
            case .breadthFirst: await check(graph.search(from: 0, using: .bfs()))
            case .depthFirst: await check(graph.search(from: 0, using: .dfs()))
            case .preorder: await check(graph.search(from: 0, using: .dfs(order: .preorder)))
            case .postorder: await check(graph.search(from: 0, using: .dfs(order: .postorder)))
            case .iterative: await check(graph.search(from: 0, using: .iterativelyDeepeningDFS()))
            #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                case .dijkstra: await check(graph.search(from: 0, using: .dijkstra(weight: .unit)))
                case .uniform: await check(graph.search(from: 0, using: .uniformCostSearch(weight: .unit)))
                case .informed: await check(graph.search(from: 0, using: .aStar(weight: .unit, heuristic: .uniform(0))))
                case .dial: await check(graph.search(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1))))
                case .binary: await check(graph.search(from: 0, using: .zeroOneBFS(weight: .uniform(1))))
            #endif
        }
    }
}
