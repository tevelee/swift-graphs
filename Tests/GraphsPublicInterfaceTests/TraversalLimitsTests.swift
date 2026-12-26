import Graphs
import Testing

@Test func combinesExclusionsAndHopLimits() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 3), (3, 4)])
    let visits = graph.search(from: 0, using: .bfs().excluding([1]).withinHops(1))
    #expect(visits.map(\.currentVertex) == [0, 2])
    let search = graph.search(from: 0, using: .dfs().excluding([1, 3]))
    #expect(Set(search.map(\.currentVertex)) == [0, 2])
    #expect(graph.shortestDistances(from: 0, using: .bfs().withinHops(0)) == [0: 0])
}

@Test func lazyDFSRemembersFinishedVerticesWithoutAnObserver() throws {
    // The first branch returns to an active vertex. The second reaches the
    // already finished first branch before discovering its own child.
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 0), (2, 1), (2, 3)])
    var candidates: [Int] = []
    let visits = Array(
        graph.search(
            from: 0,
            using: .dfs().allowingTraversal { step in
                candidates.append(step.to)
                if step.to == 2 {
                    #expect(step.context.finishTime(of: 1) == .finished(3))
                    #expect(step.context.finishTime(of: 0) == .undiscovered)
                }
                return true
            }
        )
    )

    #expect(candidates == [1, 2, 3])
    #expect(visits.map(\.currentVertex) == [1, 3, 2, 0])
    let first = try #require(visits.first)
    let last = try #require(visits.last)
    #expect(first.discoveryTime(of: 2) == .undiscovered)
    #expect(last.finishTime(of: 1) == .finished(3))
    #expect(last.finishTime(of: 0) == .finished(8))
}

@Test func reusablePoliciesPreserveOrderAndSource() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 1), (2, 3)])
    let rules: (Int, Int) -> Bool = { from, to in from != 0 || to != 1 }
    let bfs = graph.search(from: 0, using: .bfs().excluding([0, 3]).allowing(rules))
    #expect(bfs.map(\.currentVertex) == [0, 2, 1])
    let dfs = graph.search(from: 0, using: .dfs(order: .preorder).excluding([0, 3]).allowing(rules).withinDepth(1))
    #expect(Array(dfs) == [0, 2])
    let postorder = graph.search(from: 0, using: .dfs().withinDepth(1).excluding([0, 3]).allowing(rules))
    #expect(postorder.map(\.currentVertex) == [2, 0])
    #expect(graph.traverse(from: 0, using: .dfs().excluding([0, 3]).allowing(rules).withinDepth(1)).vertices == [0, 2])
    #expect(graph.traverse(from: 0, using: .bfs().excluding([0, 3]).allowing(rules).withinHops(1)).vertices == [0, 2])
    let iterative = graph.search(from: 0, using: .iterativelyDeepeningDFS(maxDepth: 2).excluding([0, 3]).allowing(rules))
    #expect(Set(iterative.map(\.currentVertex)) == [0, 1, 2])
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func weightedPoliciesRejectBeforeReadingCostsAndKeepAlternativeRoutes() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 1), (2, 3)])
        let rules: (Int, Int) -> Bool = { from, to in from != 0 || to != 1 }
        var reads: [Int] = []
        let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt>.edge { edge in
            reads.append(edge.destination)
            return 1
        }
        let dijkstra = graph.search(from: 0, using: .dijkstra(weight: weight).excluding([3]).allowing(rules))
        let uniform = graph.search(from: 0, using: .uniformCostSearch(weight: weight).excluding([3]).allowing(rules))
        let informed = graph.search(from: 0, using: .aStar(weight: weight, heuristic: .uniform(0)).excluding([3]).allowing(rules))
        #expect(dijkstra.map(\.currentVertex) == [0, 2, 1])
        #expect(uniform.map(\.currentVertex) == [0, 2, 1])
        #expect(informed.map(\.currentVertex) == [0, 2, 1])
        #expect(reads == [2, 1, 2, 1, 2, 1])
    }
#endif

@Test func policyVetoesShortCircuitAndLeaveTheSourceEligible() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2)])
    var checked: [Int] = []
    let rules: (Int, Int) -> Bool = { _, to in
        checked.append(to)
        return true
    }
    let visits = graph.search(from: 0, using: .dfs().excluding([0, 1]).allowing(rules).allowingTraversal { _, to in to != 2 })
    #expect(visits.map(\.currentVertex) == [0])
    #expect(checked == [2])
    #expect(graph.traverse(from: 0, using: .dfs().withinDepth(1, revisiting: .whenShallower).excluding([1])).vertices == [0, 2])
    #expect(Set(graph.traverse(from: 0, using: .iterativelyDeepeningDFS(maxDepth: 1).excluding([1])).vertices) == [0, 2])
}

@Test func endpointModifiersComposeInOrderAcrossSearches() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 1), (2, 3)])
    let open: (Int, Int) -> Bool = { from, to in from != 0 || to != 1 }
    var checked: [Int] = []
    let bfs = graph.search(
        from: 0,
        using: .bfs().excluding([0, 3]).allowing(open).disallowing { _, to in
            checked.append(to)
            return false
        }.withinHops(2)
    )
    #expect(bfs.map(\.currentVertex) == [0, 2, 1])
    #expect(checked == [2, 1])
    let dfs = graph.traverse(from: 0, using: .dfs().allowing(open).disallowing { _, to in to == 3 })
    #expect(dfs.vertices == [0, 2, 1])
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        var reads: [Int] = []
        let cost = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt>.edge { edge in
            reads.append(edge.destination)
            return 1
        }
        let search = graph.search(from: 0, using: .dijkstra(weight: cost).allowing(open).disallowing { _, to in to == 3 }.withinCost(2))
        #expect(search.map(\.currentVertex) == [0, 2, 1])
        #expect(reads == [2, 1])
    #endif
}

@Test func boundedDFSReopensOnlyOnAShallowerRoute() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (0, 2), (1, 2), (2, 0), (2, 3), (3, 4)])
    let ordinary = graph.traverse(from: 0, using: .dfs().withinDepth(2))
    #expect(ordinary.vertices == [0, 1, 2])
    #expect(ordinary.edges.map(\.destination) == [1, 2, 2, 2, 0, 3])
    #expect(graph.traverse(from: 0, using: .dfs().withinDepth(2, revisiting: .never)).vertices == ordinary.vertices)

    var discoveries: [Int] = []
    let result = graph.traverse(
        from: 0,
        using: .dfs().withinDepth(2, revisiting: .whenShallower).observing(.vertexDiscovered) { discoveries.append($0) }
    )
    #expect(discoveries == [0, 1, 2, 2, 3])
    #expect(result.vertices == [0, 1, 2, 3])
    #expect(result.edges.map(\.destination) == [1, 2, 2, 3])
}

@Test func boundedDFSSearchKeepsVisitSnapshotsAndRespectsPolicies() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3), (3, 4)])
    let visits = graph.search(from: 0, using: .dfs().withinDepth(2, revisiting: .whenShallower))
    let shared = visits.filter { $0.currentVertex == 2 }
    #expect(shared.map { $0.depth() } == [2, 1])
    #expect(shared.map { $0.vertices(to: 2, in: graph) } == [[0, 1, 2], [0, 2]])
    #expect(visits.first { $0.currentVertex == 3 }?.vertices(to: 3, in: graph) == [0, 2, 3])

    let blocked: (Int, Int) -> Bool = { from, to in from != 0 || to != 2 }
    let restricted = graph.search(from: 0, using: .dfs().allowing(blocked).withinDepth(2, revisiting: .whenShallower))
    #expect(restricted.map(\.currentVertex) == [2, 1, 0])
    let result = graph.traverse(from: 0, using: .dfs().withinDepth(2, revisiting: .whenShallower).allowing(blocked))
    #expect(result.vertices == [0, 1, 2])
    let zero = graph.traverse(from: 0, using: .dfs().withinDepth(0, revisiting: .whenShallower))
    #expect(zero.vertices == [0])
    #expect(zero.edges.isEmpty)
}

@Test func boundedDFSRespectsOrderAndChargesForReopeningPerIterator() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3), (3, 4)])
    let order = graph.search(from: 0, using: .dfs(order: .postorder).withinDepth(2, revisiting: .whenShallower).withinDepth(5))
    #expect(Array(order) == [2, 1, 3, 0])
    let result = graph.traverse(from: 0, using: .dfs(order: .postorder).withinDepth(5).withinDepth(2, revisiting: .whenShallower))
    #expect(result.vertices == Array(order))

    var examined: [Int] = []
    let capped = graph.search(
        from: 0,
        using: .dfs(order: .preorder).stoppingAfterExpanding(4).withinDepth(2, revisiting: .whenShallower)
            .observing(.vertexExamined) { examined.append($0) }
    )
    #expect(Array(capped.prefix(2)) == [0, 1])
    #expect(examined == [0, 1])
    examined.removeAll()
    #expect(Array(capped) == [0, 1, 2])
    #expect(examined == [0, 1, 2, 2])
    let visits = graph.search(from: 0, using: .dfs().withinDepth(2, revisiting: .whenShallower).stoppingAfterDiscovering(4))
    #expect(visits.map(\.currentVertex) == [2, 1, 2, 0])
}

@Test func boundedDFSKeepsTheTighterLimitAndLastExplicitPolicy() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3), (3, 4), (1, 5), (5, 6)])
    let bounded = OrderedDepthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>(order: .preorder).withinDepth(2, revisiting: .whenShallower)
    let closed = bounded.withinDepth(5, revisiting: .never)
    #expect(graph.traverse(from: 0, using: closed).vertices == [0, 1, 2, 5])
    #expect(graph.traverse(from: 0, using: bounded.withinDepth(5, revisiting: .whenShallower)).vertices == [0, 1, 2, 5, 3])
    #expect(graph.traverse(from: 0, using: bounded.withinDepth(1)).vertices == [0, 1, 2])
    let search = graph.search(from: 0, using: .dfs().withinDepth(2, revisiting: .whenShallower))
    let filtered = search.allowingTraversal { $0.to != 5 }
    #expect(filtered.map(\.currentVertex) == [2, 1, 3, 2, 0])
}

#if compiler(>=6.2) && (os(macOS) || os(Linux))
    @Test func searchLimitsRefuseNegativeNumbers() async {
        await #expect(processExitsWith: .failure) { _ = InlineGraph(edges: [(0, 1)]).search(from: 0, using: .bfs().withinHops(-1)) }
        await #expect(processExitsWith: .failure) { _ = InlineGraph(edges: [(0, 1)]).search(from: 0, using: .dfs().withinDepth(-1)) }
        await #expect(processExitsWith: .failure) {
            _ = InlineGraph(edges: [(0, 1)]).search(from: 0, using: .dfs().withinDepth(-1, revisiting: .whenShallower))
        }
        await #expect(processExitsWith: .failure) { _ = InlineGraph(edges: [(0, 1)]).search(from: 0, using: .iterativelyDeepeningDFS(maxDepth: -1)) }
        await #expect(processExitsWith: .failure) {
            _ = LazyTree(root: 1) { [2 * $0, 2 * $0 + 1] }.indexed(throughDepth: -1)
        }
    }
#endif
