import VerificationEngine
import VerificationModel

/// AdjacencyList iterates outgoing edges in insertion order. A recursive walk specifies
/// both DFS orders and the tree edges independently of the library's iterative forest.
private struct DFSWalk {
    var preorder: [Int] = []
    var postorder: [Int] = []
    var treeEdges: Set<Int> = []

    init(_ g: Input, from root: Int, allowing: (Arc) -> Bool) {
        var seen = Set<Int>()
        func visit(_ v: Int) {
            seen.insert(v)
            preorder.append(v)
            for (id, e) in g.edges.enumerated() where e.source == v && allowing(e) && !seen.contains(e.target) {
                treeEdges.insert(id)
                visit(e.target)
            }
            postorder.append(v)
        }
        visit(root)
    }
}

/// Select the lowest-ranked available vertex for best-first, or the oldest discovery for BFS.
private func frontierWalk(_ g: Input, from root: Int, byRank: Bool = false) -> TraversalTrace {
    var visited: [Int] = []
    var treeEdges: [Int] = []
    var seen: Set<Int> = [root]
    var pending = [root]
    while !pending.isEmpty {
        let i = byRank ? pending.indices.min { g.order[pending[$0]] < g.order[pending[$1]] }! : 0
        let v = pending.remove(at: i)
        visited.append(v)
        for (id, e) in g.edges.enumerated() where e.source == v && seen.insert(e.target).inserted {
            pending.append(e.target)
            treeEdges.append(id)
        }
    }
    return TraversalTrace(vertices: visited, edges: treeEdges)
}

private func checkOrder(_ actual: [Int], _ expected: [Int], _ rule: String) throws {
    let mismatch = (0 ..< min(actual.count, expected.count)).first { actual[$0] != expected[$0] }
    try require(actual == expected, rule, expected, actual, ["first differing index": json(mismatch ?? min(actual.count, expected.count))])
}

func checkSearch(_ g: Input, _ family: String, _ strategy: String, _ output: JSON) throws {
    if strategy == "multiSourceHops" || strategy == "multiSourceDepthLimited" {
        guard let sources = g.sources else { throw Usage("missing source list") }
        let levels = Set(sources).map { g.levels(from: $0) }
        let hops = g.vertices.map { v in levels.compactMap { $0[v] }.min() }
        if strategy == "multiSourceHops" {
            let actual = try output.decode([Int?].self)
            try require(hops == actual, "incorrect multi-source distances", hops, actual, ["sources": json(sources)])
        } else {
            let reached = g.vertices.filter { (hops[$0] ?? .max) <= g.parameter }
            let actual = try output.decode([Int].self)
            try require(
                reached == actual.sorted(),
                "incorrect bounded multi-source reachability",
                reached,
                actual,
                ["sources": json(sources), "maximum depth": json(g.parameter)]
            )
        }
        return
    }

    guard let s = g.source else { throw Usage("missing source") }
    if family == "distance", let t = g.target {
        let allowed = g.withEdges(g.edges.filter { g.order[$0.target] <= g.parameter })
        let expected = allowed.levels(from: s)[t]
        let actual = try output.decode(Int?.self)
        try require(actual == expected, "incorrect filtered hop distance", expected, actual, ["maximum destination rank": json(g.parameter)], pair: [s, t])
        return
    }
    if ["dijkstra", "uniformCost", "astar"].contains(strategy) {
        try checkWeightedSearch(g, from: s, strategy: strategy, output: output)
        return
    }
    if strategy == "depthLimited" {
        let reachable = g.levels(from: s).filter { $0.value <= g.parameter }.keys.sorted()
        let visits = try output.decode([Int].self)
        try require(visits.sorted() == reachable, "incorrect reachable set", reachable, visits)
        return
    }

    let filtered = strategy == "dfsFiltered" || strategy == "bfsFiltered"
    let allowed: (Arc) -> Bool = { !filtered || $0.weight <= g.parameter }
    let network = filtered ? g.withEdges(g.edges.filter(allowed)) : g
    let bfs = frontierWalk(network, from: s, byRank: strategy == "bestFirst")
    let dfs = DFSWalk(g, from: s, allowing: allowed)
    let dfsFinish = ["dfs", "dfsPostorder", "dfsFiltered"].contains(strategy)
    let order = dfsFinish ? dfs.postorder : (strategy == "dfsPreorder" ? dfs.preorder : bfs.vertices)
    if family == "traversal" {
        let trace = try output.decode(TraversalTrace.self)
        try checkOrder(trace.vertices, order, "incorrect traversal vertex order")
        if strategy == "bestFirst" {
            try checkOrder(trace.edges, bfs.edges, "incorrect best-first discovery edges")
        } else {
            // Every outgoing edge of every reached vertex is examined, including loops, parallel and non-tree edges.
            let expected = g.edges.indices.filter { order.contains(g.edges[$0].source) }
            try require(trace.edges.sorted() == expected, "incorrect examined edge IDs", expected, trace.edges)
            if strategy == "bfs" {
                try checkOrder(trace.edges, order.flatMap { v in expected.filter { g.edges[$0].source == v } }, "incorrect BFS edge examination order")
            } else {
                for v in dfs.preorder {
                    try checkOrder(trace.edges.filter { g.edges[$0].source == v }, expected.filter { g.edges[$0].source == v }, "incorrect DFS adjacency order")
                }
            }
        }
    } else if filtered || strategy == "iterativelyDeepening" {
        let visits = try output.decode([DistanceAndPath].self)
        let levels = network.levels(from: s)
        var vertices: [Int] = []
        var depths: [Int] = []
        for visit in visits {
            guard let route = visit.path else { throw Usage("missing search path") }
            let v = route.destination
            try require(levels[v] != nil, "visited an unreachable vertex", levels.keys.sorted(), v)
            _ = try routeCost(g, route, from: s, to: v)
            try require(route.edges.allSatisfy { allowed(g.edges[$0]) }, "search path uses a rejected edge", "only allowed edges", route.edges, pair: [s, v])
            let depth = route.edges.count
            let expected = strategy == "dfsFiltered" ? depth : levels[v]!
            try require(depth == expected && visit.distance == Double(expected), "incorrect search depth", expected, visit, pair: [s, v])
            if strategy == "dfsFiltered" {
                try require(
                    route.edges.allSatisfy(dfs.treeEdges.contains),
                    "DFS path leaves the discovery tree",
                    dfs.treeEdges.sorted(),
                    route.edges,
                    pair: [s, v]
                )
            }
            vertices.append(v)
            depths.append(depth)
        }
        if strategy == "iterativelyDeepening" {
            let expected = levels.filter { $0.value <= g.parameter }.keys.sorted()
            try require(vertices.sorted() == expected, "incorrect iterative-deepening visits", expected, vertices)
            try checkOrder(depths, depths.sorted(), "iterative deepening skipped a depth")
        } else {
            try checkOrder(vertices, order, "incorrect filtered search order")
        }
    } else {
        try checkOrder(output.decode([Int].self), order, "incorrect search vertex order")
    }
}

private func checkWeightedSearch(_ g: Input, from s: Int, strategy: String, output: JSON) throws {
    let costs = g.distances(from: s, arcs: g.edges).cost
    let visits = try output.decode([DistanceAndPath].self)
    var vertices: [Int] = []
    var scores: [Double] = []
    for visit in visits {
        guard let route = visit.path else { throw Usage("missing settled path") }
        let v = route.destination
        try require(g.vertices.contains(v), "invalid settled vertex", Array(g.vertices), v)
        try shortest(g, visit, from: s, to: v, optimum: costs[v], reportsDistance: true)
        vertices.append(v)
        scores.append(costs[v]! + (strategy == "astar" ? Double(g.heuristic![v]) : 0))
    }
    let reached = g.vertices.filter { costs[$0] != nil }
    try require(vertices.sorted() == reached, "incorrect settled vertices", reached, vertices)
    try require(vertices.first == s, "search did not start at the source", s, vertices.first)
    try require(scores == scores.sorted(), "settled out of priority order", scores.sorted(), scores, ["vertices": json(vertices)])
}
