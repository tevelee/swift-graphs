import Graphs
import Testing

@Test func breadthFirstRootsAreSeededOnceBeforeExpansion() {
    let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2), (3, 4)])
    var seen: [Int] = []
    let visits = graph.fromAnyOf([3, 3, 0]).search(using: .bfs().observing(.vertexDiscovered) { seen.append($0) })
    #expect(seen.isEmpty)
    let routes = visits.settledPaths()
    #expect(routes.path(to: 1)?.vertices == [0, 1])
    #expect(routes.path(to: 2)?.vertices == [3, 2])
    #expect(seen == [3, 0, 2, 4, 1])
    #expect(visits.map(\.origin) == [3, 0, 3, 3, 0])
    #expect(graph.fromAnyOf([3, 0]).shortestDistances(using: .bfs().withinHops(0)) == [3: 0, 0: 0])
    #expect(graph.fromAnyOf([3, 0]).search(using: .bfs().stoppingAfterDiscovering(1)).map(\.currentVertex) == [3])
    #expect(graph.fromAnyOf([]).search(using: .bfs()).map(\.currentVertex).isEmpty)
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func nearestWeightedRootCanChangeUntilSettlement() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 9)
            (3, 2, 1)
            (2, 1, 0)
            (1, 4, 1)
        }
        let visits = graph.fromAnyOf([0, 3, 0]).search(using: .dijkstra(weight: .value))
        let routes = visits.settledPaths()
        #expect(routes.path(to: 4)?.vertices == [3, 2, 1, 4])
        #expect(routes.path(to: 0)?.vertices == [0])
        #expect(visits.map(\.currentVertex).count == 5)
        #expect(graph.fromAnyOf([0, 3]).shortestDistances(using: .dijkstra(weight: .value).withinCost(1)) == [0: 0, 3: 0, 2: 1, 1: 1])
        #expect(graph.fromAnyOf([0, 3]).shortestDistances(using: .dijkstra(weight: .value).stoppingAfterExpanding(2)) == [0: 0, 3: 0])
    }
#endif

@Test func nearestRootQueriesUseCallerStorageAndStopAtTheGoal() {
    let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2), (2, 4)])
    let roots = [0, 3, 3]
    var costs = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
    graph.fromAnyOf(roots).shortestDistances(storingIn: &costs, using: .bfs())
    #expect(costs[2] == 1 && costs[4] == 2)
    #expect(graph.fromAnyOf(roots).shortestDistance(to: 4, using: .bfs()) == 2)
    #expect(graph.fromAnyOf(roots).shortestPath(to: 4, using: .bfs())?.vertices == [3, 2, 4])
    #expect(graph.fromAnyOf([]).shortestPath(to: 4, using: .bfs()) == nil)
    let index = graph.fromAnyOf(roots).search(using: .bfs()).settledPaths()
    #expect(index.origin(of: 2) == 3)
    #expect(!index.hasReached(4))
    #expect(index.origin(of: 4) == 3)
    #expect(index.origin(of: 8) == nil)
}
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func boundedSearchPropagatesAnImprovedOrigin() {
        let graph = WeightedGraph<Int, Int> {
            (0, 2, 1)
            (1, 3, 0)
            (3, 2, 0)
            (2, 4, 1)
        }
        let roots = [1, 0, 0]
        let paths = graph.fromAnyOf(roots).search(using: .zeroOneBFS(weight: .value)).settledPaths()
        #expect(paths.origin(of: 2) == 1)
        #expect(paths.path(to: 4)?.vertices == [1, 3, 2, 4])
        var costs = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        graph.fromAnyOf(roots).shortestDistances(
            storingIn: &costs,
            using: .dial(maximumEdgeWeight: 1, weight: .value)
        )
        #expect(costs[2] == 0 && costs[4] == 1)
        #expect(graph.fromAnyOf(roots).shortestDistance(to: 4, using: .zeroOneBFS(weight: .value)) == 1)
        #expect(graph.fromAnyOf(roots).shortestPath(to: 4, using: .dial(maximumEdgeWeight: 1, weight: .value))?.vertices == [1, 3, 2, 4])
        let roads = WeightedGraph<Int, UInt> {
            (0, 2, 9)
            (1, 2, 1)
            (2, 3, 1)
        }
        #expect(roads.fromAnyOf(roots).shortestPath(to: 3, using: .dijkstra(weight: .value))?.vertices == [1, 2, 3])
        #expect(roads.fromAnyOf(roots).shortestDistance(to: 3, using: .dijkstra(weight: .value)) == 2)
    }
#endif

@Test func nearestSourcePathsRespectGraphCancellationOptIn() async {
    await Task {
        let graph = InlineGraph(edges: [(0, 1), (2, 3)])
        let roots = [0, 2]
        let index = graph.fromAnyOf(roots).search(using: .bfs()).settledPaths()
        #expect(index.distance(to: 0) == 0)
        withUnsafeCurrentTask { $0?.cancel() }
        #expect(graph.fromAnyOf(roots).shortestDistance(to: 1, using: .bfs()) == 1)
        #expect(graph.fromAnyOf(roots).shortestPath(to: 1, using: .bfs())?.vertices == [0, 1])
        #expect(index.path(to: 3)?.vertices == [2, 3])
        #expect(index.hasReached(0))
    }.value
}

@Test func interruptedNearestSourceSearchDiscardsItsPartialIndex() async {
    await Task {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        _ = try? graph.withTaskCancellation { view in
            let index = view.fromAnyOf([0]).search(
                using: .bfs().observing(.vertexExamined) { vertex in
                    if vertex == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                }
            ).settledPaths()
            #expect(index.distance(to: 0) == 0)
            #expect(index.path(to: 2) == nil)
            #expect(!index.hasReached(0))
        }
    }.value
}

@Test func aPolicyCanReadTheTreeOfAnotherRoot() {
    typealias G = InlineGraph<Int, SimpleEdge<Int>>
    let graph = G(edges: [(0, 1), (2, 3), (3, 4)])
    var retained: BreadthFirstSearchVisits<G>.Visit?
    let strategy = BreadthFirstSearch<G>().allowingTraversal { step in
        guard step.from == 2 else { return true }
        retained = step.context
        return step.context.vertices(to: 1, in: graph) == [0, 1]
    }
    #expect(graph.fromAnyOf([0, 2]).search(using: strategy).map(\.currentVertex) == [0, 2, 1, 3, 4])
    #expect(retained?.vertices(to: 0, in: graph) == [0])
    #expect(retained?.vertices(to: 1, in: graph) == [0, 1])
    #expect(retained?.edges(to: 1, in: graph).map(\.source) == [0])
    #expect(retained?.path(to: 1, in: graph)?.vertices == [0, 1])
    #expect(retained?.vertices(in: graph) == [2])
    #expect(retained?.hasPath(to: 3) == false)
}

@Test func snapshotPoliciesMayContinueThroughAnotherRootsWinningVertex() {
    let graph = InlineGraph(edges: [(0, 2), (1, 2), (2, 3), (3, 4), (4, 2)])
    let strategy = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().allowingTraversal {
        $0.to != 3 || $0.context.origin == 1
    }
    for roots in [[0, 1], [1, 0], [0, 0, 1]] {
        let visits = graph.fromAnyOf(roots).search(using: strategy)
        #expect(visits.map(\.currentVertex) == [roots[0], 1 - roots[0], 2, 3, 4])
        let paths = visits.settledPaths()
        #expect(paths.path(to: 4)?.vertices == [1, 2, 3, 4])
        #expect(paths.origin(of: 3) == 1)
        #expect(graph.fromAnyOf(roots).shortestPath(to: 3, using: strategy)?.vertices == [1, 2, 3])
        #expect(graph.fromAnyOf(roots).shortestDistance(to: 3, using: strategy) == 2)
        #expect(paths.path(to: 2)?.vertices == [roots[0], 2])
        #expect(paths.path(to: 3)?.vertices == [1, 2, 3])
        #expect(graph.fromAnyOf(roots).shortestDistances(using: strategy)[3] == 2)
    }
    #expect(graph.fromAnyOf([0, 1]).shortestDistances(using: strategy.stoppingAfterExpanding(4))[3] == nil)
    #expect(graph.fromAnyOf([0, 1]).shortestDistances(using: strategy.stoppingAfterDiscovering(4))[3] == nil)
}

@Test func breadthFirstSettlementUsesIntForOneOrManySources() {
    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    let visits = graph.search(from: 0, using: .bfs())
    let hops: [Int] = visits.map(\.settledDistance)
    let depths: [Int] = visits.map { $0.depth() }
    let one: Int? = visits.settledPaths().distance(to: 2)
    let many: Int? = graph.fromAnyOf([0]).search(using: .bfs()).settledPaths().distance(to: 2)
    #expect(hops == [0, 1, 2])
    #expect(depths == [0, 1, 2])
    #expect(one == 2 && many == one)
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        let weighted: UInt? = graph.search(from: 0, using: .dijkstra(weight: .edge { _ in UInt(3) })).settledPaths().distance(to: 2)
        #expect(weighted == 6)
    #endif
}

struct NearestDistanceCancellationTests {
    private struct Vertex: Hashable {
        let id: Int
        let query: Bool

        init(_ id: Int, query: Bool = false) {
            self.id = id
            self.query = query
        }

        static func == (lhs: Vertex, rhs: Vertex) -> Bool {
            guard lhs.id == rhs.id else { return false }
            // Only the destination argument carries the probe. Frontier lookups use ordinary keys.
            if lhs.query || rhs.query { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }

        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    enum Strategy: CaseIterable {
        case bfs
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            case dijkstra, uniform, dial, zeroOne
        #endif
    }

    @Test(arguments: Strategy.allCases, [false, true])
    func cancellingDestinationMatch(_ strategy: Strategy, optedIn: Bool) async throws {
        try await Task {
            let input = InlineGraph<Vertex, SimpleEdge<Vertex>>(edges: [(Vertex(0), Vertex(1)), (Vertex(2), Vertex(3))])
            let roots = [Vertex(0), Vertex(2)]
            let target = Vertex(3, query: true)
            func distance<G: IncidenceGraph>(in graph: G) -> Int? where G.VertexDescriptor == Vertex {
                switch strategy {
                    case .bfs:
                        return graph.fromAnyOf(roots).shortestDistance(to: target, using: .bfs())
                    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                        case .dijkstra:
                            return graph.fromAnyOf(roots).shortestDistance(to: target, using: .dijkstra(weight: .unit)).map { Int($0) }
                        case .uniform:
                            return graph.fromAnyOf(roots).shortestDistance(to: target, using: .uniformCostSearch(weight: .unit)).map { Int($0) }
                        case .dial:
                            return graph.fromAnyOf(roots).shortestDistance(to: target, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1)))
                        case .zeroOne:
                            return graph.fromAnyOf(roots).shortestDistance(to: target, using: .zeroOneBFS(weight: .uniform(1)))
                    #endif
                }
            }
            let view = try input.withTaskCancellation { $0 }
            let result = optedIn ? distance(in: view) : distance(in: input)
            #expect(Task.isCancelled)
            #expect(result == (optedIn ? nil : 1))
        }.value
    }
}

@MainActor
@Test(arguments: [false, true])
func interruptedNearestIteratorStaysFinished(duringVisit: Bool) async throws {
    let graph = try InlineGraph(edges: [(0, 1), (2, 3)]).withTaskCancellation { $0 }
    var interrupt = false
    var examined: [Int] = []
    let visits = graph.fromAnyOf([0, 2]).search(
        using: .bfs().observing(.vertexExamined) { vertex in
            examined.append(vertex)
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
        }
    )
    var iterator = visits.makeIterator()
    #expect(iterator.next()?.currentVertex == 0)
    await Task { @MainActor in
        interrupt = duringVisit
        if !duringVisit { withUnsafeCurrentTask { $0?.cancel() } }
        #expect(iterator.next() == nil)
        #expect(Task.isCancelled)
        interrupt = false
    }.value

    // The parent task can start a fresh search, but cannot revive an exhausted iterator.
    let before = examined
    #expect(iterator.next() == nil)
    #expect(examined == before)
    #expect(visits.map(\.currentVertex) == [0, 2, 1, 3])
}

@MainActor
@Test(arguments: [false, true])
func cancellationDuringRootDiscoveryOnlyStopsOptedInIterators(optedIn: Bool) async throws {
    let input = InlineGraph(edges: [(0, 1), (1, 3), (2, 3)])

    func check<G: IncidenceGraph>(_ graph: G) async where G.VertexDescriptor == Int {
        var seen: [Int] = []
        let visits = graph.fromAnyOf([0, 2]).search(
            using: .bfs().observing(.vertexDiscovered) { vertex in
                seen.append(vertex)
                if seen.count == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        )
        var iterator: MultiSourceVisits<BreadthFirstSearchVisits<G>, Int>.Iterator?
        await Task { @MainActor in
            iterator = visits.makeIterator()
            #expect(Task.isCancelled)
        }.value
        // Resume from the active parent without ever calling next() in the cancelled task.
        var vertices: [Int] = []
        while let visit = iterator?.next() { vertices.append(visit.currentVertex) }
        #expect(vertices == (optedIn ? [] : [0, 2, 1, 3]))
        #expect(seen == (optedIn ? [0] : [0, 2, 1, 3]))
        #expect(visits.settledPaths().path(to: 3)?.vertices == [2, 3])
    }

    if optedIn {
        await check(try input.withTaskCancellation { $0 })
    } else {
        await check(input)
    }
}

extension NearestDistanceCancellationTests {
    private final class Root: Hashable {
        var onHash: () -> Void = {}
        static func == (lhs: Root, rhs: Root) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            onHash()
            hasher.combine(ObjectIdentifier(self))
        }
    }

    @MainActor
    @Test(arguments: Strategy.allCases, 0 ... 2)
    func interruptedSeedCannotPublishPartialFrontier(_ strategy: Strategy, index: Int) async throws {
        let roots = [Root(), Root(), Root()]
        let end = Root()
        let input = InlineGraph(edges: [(roots[0], roots[1]), (roots[1], roots[2]), (roots[2], end)])
        let graph = try input.withTaskCancellation { $0 }

        func check<Search: SettledSearch>(_ visits: Search) async where Search.Element.Vertex == Root {
            var iterator: Search.Iterator?
            await Task { @MainActor in
                roots[index].onHash = { withUnsafeCurrentTask { $0?.cancel() } }
                iterator = visits.makeIterator()
                roots[index].onHash = {}
                #expect(Task.isCancelled)
            }.value
            #expect(iterator?.next() == nil)
            #expect(iterator?.next() == nil)
            let fresh = visits.settledPaths()
            #expect(fresh.path(to: end)?.vertices == [roots[2], end])
            #expect(roots.allSatisfy(fresh.hasReached))
        }

        switch strategy {
            case .bfs: await check(graph.fromAnyOf(roots).search(using: .bfs()))
            #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                case .dijkstra: await check(graph.fromAnyOf(roots).search(using: .dijkstra(weight: .unit)))
                case .uniform: await check(graph.fromAnyOf(roots).search(using: .uniformCostSearch(weight: .unit)))
                case .dial: await check(graph.fromAnyOf(roots).search(using: .dial(maximumEdgeWeight: 1, weight: .uniform(1))))
                case .zeroOne: await check(graph.fromAnyOf(roots).search(using: .zeroOneBFS(weight: .uniform(1))))
            #endif
        }
    }
}
