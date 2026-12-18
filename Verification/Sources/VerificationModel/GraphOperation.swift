/// The shape of a generated graph and its query. Several algorithms can use the same profile.
package struct GraphInputProfile: Sendable {
    package enum Query: Sendable { case wholeGraph, singleSource, endpoints, allPairs, multiSource, multiGoal, flow }
    package enum Layout: Sendable { case multigraph, mixedDensity, uniqueArcs, bipartite, grid, edgeless, ring }
    package enum Weights: Sendable { case nonnegative, finiteSigned, unrestricted }
    package enum WeightDomain: Sendable { case nonnegative, finiteSigned, signed }
    package enum Parameter: String, Sendable {
        case raw = "parameter"
        case k, maxDepth, maxEdgeWeight, maxDestinationRank
    }
    package enum Heuristic: Sendable { case none, consistent, admissible }

    package let query: Query
    package let layout: Layout
    /// The built-in distribution can sample a narrower domain than a user-supplied graph.
    package let weights: Weights
    package let weightDomain: WeightDomain
    package let parameter: Parameter
    package let parameterIsProbability: Bool
    package let heuristic: Heuristic

    package init(
        query: Query = .wholeGraph,
        layout: Layout = .multigraph,
        weights: Weights? = nil,
        heuristic: Heuristic = .none,
        weightDomain: WeightDomain? = nil,
        parameter: Parameter = .raw,
        parameterIsProbability: Bool = false
    ) {
        self.query = query
        self.layout = layout
        let sampledWeights = weights ?? (weightDomain == .finiteSigned ? .finiteSigned : .nonnegative)
        self.weights = sampledWeights
        switch sampledWeights {
            case .finiteSigned: self.weightDomain = weightDomain ?? .finiteSigned
            case .nonnegative: self.weightDomain = weightDomain ?? .nonnegative
            case .unrestricted: self.weightDomain = weightDomain ?? .signed
        }
        self.parameter = parameter
        self.parameterIsProbability = parameterIsProbability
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
    package enum Lane: Sendable { case paths, search, networks, quotients, analysis, relations }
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
        weights: GraphInputProfile.WeightDomain = .signed,
        sampling: GraphInputProfile.Weights? = nil,
        heuristic: GraphInputProfile.Heuristic = .none,
        parameter: GraphInputProfile.Parameter = .raw,
        parameterIsProbability: Bool = false
    ) -> [Self] {
        let profile = GraphInputProfile(
            query: query,
            layout: layout,
            weights: sampling,
            heuristic: heuristic,
            weightDomain: weights,
            parameter: parameter,
            parameterIsProbability: parameterIsProbability
        )
        return strategies.map { Self(family: family, strategy: $0, lane: lane, profile: profile) }
    }

    /// Keep family and strategy order stable for the CLI and reports.
    package static let all: [Self] = [
        group("articulation", .networks, ["tarjan"]),
        group("centrality", .analysis, ["degree", "closeness", "betweenness", "pageRank"]),
        group("eigenvector", .analysis, ["incoming", "weighted", "reversed"]),
        group("cliques", .analysis, ["bronKerbosch"], layout: .mixedDensity),
        group("color", .analysis, ["greedy", "dsatur", "welshPowell"]),
        group("communities", .analysis, ["louvain"]),
        group("components", .networks, ["strongSinglePass"]),
        group("components", .networks, ["dfs", "dfsDirected", "unionFind", "weakLabels", "tarjan", "kosaraju"]),
        group("condensation", .quotients, ["default", "tarjan", "kosaraju"]),
        group("cut", .networks, ["stoerWagner"], weights: .nonnegative),
        group("distance", .paths, ["hops"], query: .singleSource),
        group("distance", .paths, ["weighted"], query: .singleSource, weights: .nonnegative),
        group("distance", .paths, ["matrix"], query: .singleSource, layout: .uniqueArcs, weights: .nonnegative),
        group("distance", .paths, ["csr", "coo", "reversed", "undirected"], query: .singleSource, weights: .nonnegative),
        group("distance", .paths, ["negativeCycleSPFA", "negativeCycleBellmanFord"], query: .singleSource, sampling: .unrestricted),
        group("distance", .paths, ["dial"], query: .singleSource, weights: .nonnegative),
        group("distance", .paths, ["spfa", "bellmanFord"], query: .singleSource, weights: .finiteSigned),
        group("distance", .paths, ["floydWarshall", "johnson"], query: .allPairs, weights: .finiteSigned),
        group("distance", .search, ["multiSourceHops"], query: .multiSource),
        group("distance", .search, ["bfsFiltered"], query: .endpoints, parameter: .maxDestinationRank),
        group("drawing", .analysis, ["observedLeftRight"], layout: .mixedDensity),
        group("drawing", .analysis, ["chrobakPayne"], layout: .mixedDensity),
        group("euler", .analysis, ["path", "cycle", "singlePass", "undirected"]),
        group("flow", .networks, ["dinic", "edmondsKarp", "fordFulkerson"], query: .flow),
        group("flow", .networks, ["minCost"], query: .flow, weights: .finiteSigned),
        group("forest", .networks, ["prim", "kruskal", "boruvka"]),
        group("generation", .analysis, ["erdosRenyi"], layout: .edgeless, parameterIsProbability: true),
        group("generation", .analysis, ["barabasiAlbert"], layout: .edgeless),
        group("generation", .analysis, ["wattsStrogatz"], layout: .ring, parameterIsProbability: true),
        group("hamilton", .analysis, ["path", "cycle", "singlePass", "undirected"], layout: .mixedDensity),
        group("isomorphism", .analysis, ["vf2", "weisfeilerLehman", "enhanced"], layout: .mixedDensity),
        group("matching", .networks, ["blossom"]),
        group("matching", .networks, ["hopcroftKarp"], layout: .bipartite),
        group("matching", .networks, ["hungarianMinimizing", "hungarianMaximizing"], layout: .bipartite, sampling: .unrestricted),
        group("orbit", .paths, ["firstVisit", "floyd"], query: .singleSource),
        group("orderedColoring", .analysis, ["sorted", "largestDegreeFirst", "smallestLast", "reverseCuthillMcKee"]),
        group("ordering", .analysis, ["smallestLast", "reverseCuthillMcKee"]),
        group("path", .paths, ["dijkstra", "bidirectional", "astar"], query: .endpoints, weights: .nonnegative),
        group("path", .paths, ["astarConsistent"], query: .endpoints, weights: .nonnegative, heuristic: .consistent),
        group("path", .paths, ["astarAdmissible"], query: .endpoints, weights: .nonnegative, heuristic: .admissible),
        group("path", .paths, ["hierarchy"], query: .allPairs, weights: .nonnegative),
        group("path", .paths, ["until"], query: .endpoints, weights: .nonnegative),
        group("path", .paths, ["dijkstraUntilAny"], query: .multiGoal, weights: .nonnegative),
        group("path", .paths, ["astarUntilAny"], query: .multiGoal, weights: .nonnegative, heuristic: .admissible),
        group("path", .paths, ["gridAStar", "gridDijkstra"], query: .endpoints, layout: .grid, weights: .nonnegative),
        group("path", .paths, ["savedBellmanFord", "savedSPFA"], query: .endpoints, weights: .finiteSigned, sampling: .nonnegative),
        group("paths", .paths, ["all"], query: .endpoints),
        group("paths", .paths, ["shortest"], query: .endpoints, weights: .nonnegative),
        group("paths", .paths, ["yen"], query: .endpoints, weights: .nonnegative, parameter: .k),
        group("planarity", .analysis, ["embedding", "leftRight", "eulerFormula", "edgeBound"], layout: .mixedDensity),
        group("properties", .networks, ["bipartite", "bipartiteBFSDirected", "bipartiteDFSDirected", "connected", "cyclic", "tree"]),
        group("relations", .relations, PathRelation.allCases.map(\.rawValue), query: .endpoints, weights: .nonnegative),
        group("quotient", .quotients, ["partition"]),
        group("search", .search, ["bfs", "dfs"], query: .singleSource),
        group("search", .search, ["depthLimited"], query: .singleSource, parameter: .maxDepth),
        group("search", .search, ["bfsFiltered", "dfsFiltered"], query: .singleSource, parameter: .maxEdgeWeight),
        group("search", .search, ["dfsPreorder", "dfsPostorder"], query: .singleSource),
        group("search", .search, ["iterativelyDeepening"], query: .singleSource, parameter: .maxDepth),
        group("search", .search, ["dijkstra", "uniformCost"], query: .singleSource, weights: .nonnegative),
        group("search", .search, ["astar"], query: .endpoints, weights: .nonnegative, heuristic: .consistent),
        group("topology", .networks, ["dfs", "kahn", "priority"]),
        group("traversal", .search, ["bfs", "dfsPreorder", "dfsPostorder", "bestFirst"], query: .singleSource),
        group("traversal", .search, ["multiSourceDepthLimited"], query: .multiSource, parameter: .maxDepth),
        group("weightedCommunities", .analysis, ["sorted", "largestDegreeFirst"], weights: .nonnegative),
    ].flatMap { $0 }

    package static func named(_ id: String) -> Self? { all.first { $0.id == id } }
}
