import Graphs
import Testing

struct OperationCountTests {
    @Test(arguments: [1, 16, 128])
    func spanningLinkLookupUsesTheSelectedIndex(size: Int) throws {
        let graph = GraphFamily.star.make(size: size).graph
        let forest = try #require(MinimumSpanningForest(in: graph, vertices: 0 ... size, edges: Array(0 ..< size), totalWeight: size))
        let tree = try #require(MinimumSpanningTree(in: graph, vertices: 0 ... size, edges: Array(0 ..< size), totalWeight: size))
        let sources = graph.sources.count
        let destinations = graph.destinations.count
        for leaf in 1 ... size {
            #expect(forest.edge(from: 0, to: leaf) == leaf - 1)
            #expect(tree.edge(from: 0, to: leaf) == leaf - 1)
            #expect(tree.edge(from: leaf, to: 0) == nil)
        }
        #expect(graph.sources.count == sources && graph.destinations.count == destinations)
        #expect(graph.rows.isEmpty && graph.incomingRows.isEmpty)
    }

    // Multi-source BFS promises one expansion per reached vertex.
    // These tighter per-operation ceilings are regression budgets for the current strategies.
    private func checkTraversal(_ graph: CountedGraph, reached: Range<Int>) {
        let edges = graph.arcs.indices.filter { reached.contains(graph.arcs[$0].0) }
        #expect(graph.localOnly)
        #expect(graph.rows.sorted() == Array(reached))
        let singlePass = graph.sequences.allSatisfy(\.consumedOnce)
        #expect(singlePass)
        #expect(graph.destinations.sorted() == edges)
        #expect(graph.degrees.count <= reached.count)
        #expect(graph.sources.count <= edges.count)
    }

    @Test(arguments: GraphFamily.allCases, [1, 2, 8, 32])
    func overlappingRootsShareReachabilityRows(_ family: GraphFamily, size: Int) throws {
        for cancellable in [false, true] {
            let (graph, reached) = family.make(size: size)
            let roots = CountedSequence([0, reached.upperBound - 1, 0])
            let vertices =
                cancellable
                ? try graph.withTaskCancellation { $0.reachableVertices(fromAnyOf: roots) }
                : graph.reachableVertices(fromAnyOf: roots)
            #expect(roots.consumedOnce)
            #expect(vertices == Set(reached))
            checkTraversal(graph, reached: reached)
        }
    }

    @Test(arguments: GraphFamily.allCases, [1, 2, 8, 32])
    func linearTraversal(_ family: GraphFamily, size: Int) {
        let (graph, reached) = family.make(size: size)
        let roots = CountedSequence([0, 0])
        var map = CountedMap<Int?>(nil)
        graph.shortestDistances(fromAnyOf: roots, storingIn: &map)
        #expect(roots.consumedOnce)
        #expect(map.writes.sorted() == Array(reached))
        #expect(map.reads.count <= roots.elements.count + graph.edgePulls)
        checkTraversal(graph, reached: reached)

        let dfs = family.make(size: size).graph
        #expect(dfs.search(from: 0, using: .dfs()).map(\.currentVertex).sorted() == Array(reached))
        checkTraversal(dfs, reached: reached)

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            let weighted = family.make(size: size).graph
            var labels = CountedMap<UInt?>(nil)
            // Descending costs leave stale queue entries for parallel edges.
            let weight = weighted.weight { UInt(weighted.arcs.count - $0) }
            let complete = weighted.shortestDistances(from: 0, storingIn: &labels, using: .dijkstra(weight: weight))
            #expect(complete)
            #expect(labels.values.keys.sorted() == Array(reached))
            checkTraversal(weighted, reached: reached)
            #expect(weighted.costs.sorted() == weighted.destinations.sorted())
            #expect(labels.writes.count <= 1 + weighted.edgePulls)
            #expect(labels.reads.count <= labels.writes.count + weighted.edgePulls)
        #endif
    }

    @Test(arguments: [1, 8, 128])
    func stopsAtDiscovery(size: Int) {
        let graph = GraphFamily.star.make(size: size).graph
        #expect(graph.shortestDistance(from: 0, to: 1) == 1)
        #expect(graph.localOnly && graph.rows == [0])
        #expect(graph.sequences.first?.pulls == 1)

        let limited = GraphFamily.star.make(size: size).graph
        #expect(limited.search(from: 0, using: .bfs().stoppingAfterDiscovering(2)).map(\.currentVertex) == [0, 1])
        #expect(limited.rows == [0] && limited.edgePulls == 1)
    }

    @Test func multiSourceSearchSavesSinglePassInput() {
        let roots = CountedSequence([0, 0, 2])
        let graph = GraphFamily.chain.make(size: 3).graph
        let search = graph.search(fromAnyOf: roots, using: .bfs())
        #expect(graph.rows.isEmpty)
        for _ in 0 ..< 2 {
            #expect(search.map(\.currentVertex).sorted() == [0, 1, 2, 3])
        }
        #expect(roots.consumedOnce)
        #expect(graph.localOnly && graph.edgePulls == 6)
    }

    @Test func distanceRowsPullOnlyRequestedSources() {
        let graph = GraphFamily.disconnected.make(size: 64).graph
        let rows = graph.lazy.shortestDistancesForAllPairs(repeating: .bfs())
        #expect(graph.listings.isEmpty)
        var iterator = rows.makeIterator()
        let first = iterator.next()
        #expect(first?.distances == [0: 0, 1: 1])
        #expect(graph.rows == [0, 1])
        #expect(graph.listings.count == 1 && graph.listings.first?.pulls == 1)
        let second = iterator.next()
        #expect(second?.distances == [1: 0])
        #expect(graph.listings.count == 1 && graph.listings.first?.pulls == 2)
        #expect(graph.rows == [0, 1])
    }

    @Test(arguments: [1, 4, 12])
    func tiedPathsFollowOnlyRequestedBranches(layers: Int) throws {
        let graph = GraphFamily.diamonds.make(size: layers).graph
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let paths = saved.paths(to: 3 * layers, in: graph).makeIterator()
        #expect(graph.sources.isEmpty)
        let first = try #require(paths.next())
        #expect(first.edges.count == 2 * layers)
        #expect(graph.sources.count == 2 * layers)
        let second = try #require(paths.next())
        #expect(first.edges != second.edges)
        #expect(graph.sources.count <= 4 * layers)
        #expect(graph.edgePulls == 4 * layers)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func settledQueriesResumeAndMemoizationSkipsReconstruction() {
            let graph = GraphFamily.chain.make(size: 16).graph
            let weights = CountedMap<UInt>(1)
            let routes = graph.search(from: 0, using: .dijkstra(weight: .map(weights))).settledPaths()
            let paths = routes.paths().memoized()
            #expect(!routes.hasReached(0))
            #expect(graph.rows.isEmpty && weights.reads.isEmpty)
            #expect(routes[4] == 4)
            #expect(!routes.hasReached(5))
            #expect(graph.rows.count <= 5 && weights.reads.count <= 5)
            let prefix = graph.rows
            #expect(routes[2] == 2 && routes.origin(of: 3) == 0)
            #expect(graph.rows == prefix && graph.sources.isEmpty)
            #expect(paths[4]?.edges.count == 4)
            let reconstructed = graph.sources
            #expect(reconstructed.count == 4)
            #expect(routes[16] == 16)
            #expect(paths[4]?.vertices == Array(0 ... 4))
            #expect(graph.sources == reconstructed)
            #expect(routes[17] == nil)
            let exhausted = graph.rows
            #expect(routes[18] == nil)
            #expect(graph.rows == exhausted && graph.localOnly)
            #expect(graph.rows == Array(0 ... 16))
            #expect(weights.reads == Array(0 ..< 16))
        }

        @Test func policyPrecedesCostLookup() {
            let graph = GraphFamily.star.make(size: 64).graph
            let strategy = Dijkstra(weight: graph.weight { _ in UInt(1) }).allowing { _, next in next == 1 }
            #expect(graph.shortestDistances(from: 0, using: strategy) == [0: 0, 1: 1])
            #expect(graph.costs == [0])
        }
    #endif
}
