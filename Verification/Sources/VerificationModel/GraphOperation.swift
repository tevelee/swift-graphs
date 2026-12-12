/// The shape of a generated graph and its query. Several algorithms can use the same profile.
package struct GraphInputProfile: Sendable {
    package enum Query: Sendable { case wholeGraph, endpoints, allPairs, multiSource, multiGoal, flow }
    package enum Layout: Sendable { case multigraph, mixedDensity, uniqueArcs, bipartite, grid, edgeless, ring }
    package enum Weights: Sendable { case nonnegative, finiteSigned, unrestricted }
    package enum Heuristic: Sendable { case none, consistent, admissible }

    package let query: Query
    package let layout: Layout
    package let weights: Weights
    package let heuristic: Heuristic

    package init(query: Query = .wholeGraph, layout: Layout = .multigraph, weights: Weights = .nonnegative, heuristic: Heuristic = .none) {
        self.query = query
        self.layout = layout
        self.weights = weights
        self.heuristic = heuristic
    }

    package var needsEndpoints: Bool { heuristic != .none || (query != .wholeGraph && query != .multiSource) }
    package var minimumVertices: Int {
        if layout == .ring { return 3 }
        if query == .flow { return 2 }
        return needsEndpoints ? 1 : 0
    }
}

/// Shared registration for a graph algorithm's probe, reference checks and input profile.
package struct GraphOperation: Sendable {
    package enum Lane: Sendable { case paths, search, networks, analysis }
    package let family: String
    package let strategy: String
    package let lane: Lane
    package let profile: GraphInputProfile
    package var id: String { family + "/" + strategy }

    package init(family: String, strategy: String, lane: Lane, profile: GraphInputProfile = .init()) {
        self.family = family
        self.strategy = strategy
        self.lane = lane
        self.profile = profile
    }

    private static func group(
        _ family: String,
        _ lane: Lane,
        _ strategies: [String],
        query: GraphInputProfile.Query = .wholeGraph,
        layout: GraphInputProfile.Layout = .multigraph,
        weights: GraphInputProfile.Weights = .nonnegative,
        heuristic: GraphInputProfile.Heuristic = .none
    ) -> [Self] {
        let profile = GraphInputProfile(query: query, layout: layout, weights: weights, heuristic: heuristic)
        return strategies.map { Self(family: family, strategy: $0, lane: lane, profile: profile) }
    }

    /// Keep family and strategy order stable for the CLI and reports.
    package static let all: [Self] = [
        group("articulation", .networks, ["tarjan"]),
        group("centrality", .analysis, ["degree", "closeness", "betweenness", "pageRank"]),
        group("cliques", .analysis, ["bronKerbosch"], layout: .mixedDensity),
        group("color", .analysis, ["greedy", "dsatur", "welshPowell"]),
        group("communities", .analysis, ["louvain"]),
        group("components", .networks, ["dfs", "dfsDirected", "unionFind", "weakLabels", "tarjan", "kosaraju"]),
        group("cut", .networks, ["stoerWagner"]),
        group("distance", .paths, ["hops", "weighted"], query: .endpoints),
        group("distance", .paths, ["matrix"], query: .endpoints, layout: .uniqueArcs),
        group("distance", .paths, ["csr", "coo", "reversed", "undirected"], query: .endpoints),
        group("distance", .paths, ["negativeCycleSPFA", "negativeCycleBellmanFord"], query: .endpoints, weights: .unrestricted),
        group("distance", .paths, ["dial"], query: .endpoints),
        group("distance", .paths, ["spfa", "bellmanFord"], query: .endpoints, weights: .finiteSigned),
        group("distance", .paths, ["floydWarshall", "johnson"], query: .allPairs, weights: .finiteSigned),
        group("distance", .search, ["multiSourceHops"], query: .multiSource),
        group("distance", .search, ["bfsFiltered"], query: .endpoints),
        group("drawing", .analysis, ["chrobakPayne"], layout: .mixedDensity),
        group("euler", .analysis, ["path", "cycle"]),
        group("flow", .networks, ["dinic", "edmondsKarp", "fordFulkerson"], query: .flow),
        group("flow", .networks, ["minCost"], query: .flow, weights: .finiteSigned),
        group("forest", .networks, ["prim", "kruskal", "boruvka"]),
        group("generation", .analysis, ["erdosRenyi", "barabasiAlbert"], layout: .edgeless),
        group("generation", .analysis, ["wattsStrogatz"], layout: .ring),
        group("hamilton", .analysis, ["path", "cycle"], layout: .mixedDensity),
        group("isomorphism", .analysis, ["vf2", "weisfeilerLehman", "enhanced"], layout: .mixedDensity),
        group("matching", .networks, ["hopcroftKarp"], layout: .bipartite),
        group("orbit", .paths, ["firstVisit", "floyd"], query: .endpoints),
        group("ordering", .analysis, ["smallestLast", "reverseCuthillMcKee"]),
        group("path", .paths, ["dijkstra", "bidirectional", "astar"], query: .endpoints),
        group("path", .paths, ["astarConsistent"], query: .endpoints, heuristic: .consistent),
        group("path", .paths, ["astarAdmissible"], query: .endpoints, heuristic: .admissible),
        group("path", .paths, ["hierarchy"], query: .allPairs),
        group("path", .paths, ["until"], query: .endpoints),
        group("path", .paths, ["dijkstraUntilAny"], query: .multiGoal),
        group("path", .paths, ["astarUntilAny"], query: .multiGoal, heuristic: .admissible),
        group("path", .paths, ["gridAStar", "gridDijkstra"], query: .endpoints, layout: .grid),
        group("path", .paths, ["savedBellmanFord", "savedSPFA"], query: .endpoints),
        group("paths", .paths, ["all", "shortest", "yen"], query: .endpoints),
        group("planarity", .analysis, ["embedding"], layout: .mixedDensity),
        group("properties", .networks, ["bipartite", "bipartiteBFSDirected", "bipartiteDFSDirected", "connected", "cyclic", "tree"]),
        group(
            "search",
            .search,
            ["bfs", "dfs", "depthLimited", "bfsFiltered", "dfsFiltered", "dfsPreorder", "dfsPostorder", "iterativelyDeepening", "dijkstra", "uniformCost"],
            query: .endpoints
        ),
        group("search", .search, ["astar"], query: .endpoints, heuristic: .consistent),
        group("topology", .networks, ["dfs", "kahn"]),
        group("traversal", .search, ["bfs", "dfsPreorder", "dfsPostorder", "bestFirst"], query: .endpoints),
        group("traversal", .search, ["multiSourceDepthLimited"], query: .multiSource),
    ].flatMap { $0 }

    package static func named(_ id: String) -> Self? { all.first { $0.id == id } }
}
