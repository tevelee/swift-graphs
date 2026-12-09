import VerificationModel

let families: [String: [String]] = [
    "path": [
        "dijkstra", "bidirectional", "astar", "astarConsistent", "astarAdmissible", "hierarchy", "until", "dijkstraUntilAny", "astarUntilAny", "gridAStar",
        "gridDijkstra",
    ],
    "distance": [
        "hops", "weighted", "matrix", "csr", "coo", "reversed", "undirected", "negativeCycleSPFA", "negativeCycleBellmanFord", "dial", "spfa", "bellmanFord",
        "floydWarshall", "johnson", "multiSourceHops", "bfsFiltered",
    ],
    "paths": ["all", "shortest", "yen"],
    "search": [
        "bfs", "dfs", "depthLimited", "bfsFiltered", "dfsFiltered", "dfsPreorder", "dfsPostorder", "iterativelyDeepening", "dijkstra", "uniformCost", "astar",
    ],
    "traversal": ["bfs", "dfsPreorder", "dfsPostorder", "bestFirst", "multiSourceDepthLimited"],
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
let multiSource: Set<String> = ["distance/multiSourceHops", "traversal/multiSourceDepthLimited"]
let multiGoal: Set<String> = ["path/dijkstraUntilAny", "path/astarUntilAny"]
let informed: Set<String> = ["path/astarConsistent", "path/astarAdmissible", "path/astarUntilAny", "search/astar"]
let gridPaths: Set<String> = ["path/gridAStar", "path/gridDijkstra"]

extension Input {
    var vertices: Range<Int> { 0 ..< count }
    func validate(for op: String) throws {
        let family = String(op.prefix { $0 != "/" })
        guard operations.contains(op), isWellFormed else { throw Usage("invalid graph for \(op)") }
        if ["path", "paths", "distance", "search", "traversal", "orbit", "flow"].contains(family), !multiSource.contains(op), source == nil || target == nil {
            throw Usage("\(op) requires query endpoints")
        }
        if multiSource.contains(op), sources == nil { throw Usage("\(op) needs a source list") }
        if multiGoal.contains(op), goals == nil { throw Usage("\(op) needs a goal list") }
        if gridPaths.contains(op), grid == nil { throw Usage("\(op) needs a grid layout") }
        if informed.contains(op) {
            guard let h = heuristic, h.count == count, h.allSatisfy({ $0 >= 0 }), edges.allSatisfy({ $0.weight >= 0 }) else {
                throw Usage("\(op) needs a nonnegative estimate per vertex and nonnegative edge weights")
            }
            let bounds = distancesToGoals(multiGoal.contains(op) ? goals! : [target!])
            guard vertices.allSatisfy({ Double(h[$0]) <= (bounds[$0] ?? .infinity) }) else { throw Usage("inadmissible heuristic for \(op)") }
            if op == "path/astarConsistent" || op == "search/astar" {
                guard edges.allSatisfy({ Double(h[$0.source]) <= Double($0.weight) + Double(h[$0.target]) }) else {
                    throw Usage("inconsistent heuristic for \(op)")
                }
            }
        }
        if family == "flow", source == target || edges.contains(where: { $0.capacity < 0 }) { throw Usage("invalid flow input") }
        if family == "matching", edges.contains(where: { $0.source % 2 != 0 || $0.target % 2 != 1 }) { throw Usage("invalid bipartite input") }
        if op == "generation/wattsStrogatz", count < 3 { throw Usage("a degree-two ring requires three vertices") }
    }
}
