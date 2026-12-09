import VerificationModel

let families: [String: [String]] = [
    "path": ["dijkstra", "bidirectional", "astar", "hierarchy", "until"],
    "distance": [
        "hops", "weighted", "matrix", "csr", "coo", "reversed", "undirected", "negativeCycleSPFA", "negativeCycleBellmanFord", "dial", "spfa", "bellmanFord",
        "floydWarshall", "johnson",
    ],
    "paths": ["all", "shortest", "yen"],
    "search": ["bfs", "dfs", "depthLimited"],
    "orbit": ["firstVisit", "floyd"],
    "components": ["dfs", "unionFind", "weakLabels", "tarjan", "kosaraju"],
    "topology": ["dfs", "kahn"],
    "properties": ["bipartite", "connected", "cyclic", "tree"],
    "articulation": ["tarjan"],
    "forest": ["prim", "kruskal", "boruvka"],
    "cut": ["stoerWagner"],
    "flow": ["dinic", "edmondsKarp", "fordFulkerson", "minCost"],
    "matching": ["hopcroftKarp"],
    "color": ["greedy", "dsatur", "welshPowell"],
    "cliques": ["bronKerbosch"],
    "communities": ["louvain"],
    "centrality": ["degree", "closeness", "betweenness", "pageRank"],
    "ordering": ["smallestLast", "reverseCuthillMcKee"],
    "euler": ["path", "cycle"],
    "hamilton": ["path", "cycle"],
    "isomorphism": ["vf2", "weisfeilerLehman", "enhanced"],
    "planarity": ["embedding"],
    "drawing": ["chrobakPayne"],
    "generation": ["erdosRenyi", "barabasiAlbert", "wattsStrogatz"],
]
let operations = families.keys.sorted().flatMap { family in families[family]!.map { family + "/" + $0 } }

let allPairs: Set<String> = ["path/hierarchy", "distance/floydWarshall", "distance/johnson"]

extension Input {
    var vertices: Range<Int> { 0 ..< count }
    func validate(for op: String) throws {
        let family = String(op.prefix { $0 != "/" })
        guard operations.contains(op), (0 ... 8).contains(count), edges.count <= 64,
            order.sorted() == Array(vertices), (0 ... 32).contains(parameter),
            [source, target].compactMap({ $0 }).allSatisfy(vertices.contains),
            edges.allSatisfy({ vertices.contains($0.source) && vertices.contains($0.target) })
        else {
            throw Usage("invalid graph for \(op)")
        }
        if ["path", "paths", "distance", "search", "orbit", "flow"].contains(family), source == nil || target == nil {
            throw Usage("\(op) requires query endpoints")
        }
        if family == "flow", source == target || edges.contains(where: { $0.capacity < 0 }) { throw Usage("invalid flow input") }
        if family == "matching", edges.contains(where: { $0.source % 2 != 0 || $0.target % 2 != 1 }) { throw Usage("invalid bipartite input") }
        if op == "generation/wattsStrogatz", count < 3 { throw Usage("a degree-two ring requires three vertices") }
    }
}
