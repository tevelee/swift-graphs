import Algorithms
import VerificationEngine
import VerificationModel

/// Wagner's criterion on bounded simple graphs. Vertex/edge deletion is implicit
/// in the subgraph tests; contracting an edge enumerates larger branch sets.
func isPlanar(_ adjacency: [Set<Int>]) -> Bool {
    var seen = Set<[Int]>()
    func forbidden(_ graph: [Set<Int>]) -> Bool {
        guard graph.count >= 5 else { return false }
        let edgeCount = graph.reduce(0) { $0 + $1.count } / 2
        guard edgeCount >= 9 else { return false }
        if edgeCount > 3 * graph.count - 6 { return true }
        let masks = graph.map { $0.reduce(0) { $0 | (1 << $1) } }
        guard seen.insert(masks).inserted else { return false }
        for five in graph.indices.combinations(ofCount: 5) {
            if five.allSatisfy({ v in five.allSatisfy { $0 == v || graph[v].contains($0) } }) { return true }
        }
        for three in graph.indices.combinations(ofCount: 3) {
            if graph[three[0]].intersection(graph[three[1]]).intersection(graph[three[2]]).count >= 3 { return true }
        }
        guard graph.count > 5 else { return false }
        for u in graph.indices {
            for v in graph[u] where v > u {
                func label(_ w: Int) -> Int { w == v ? u : (w > v ? w - 1 : w) }
                var reduced = Array(repeating: Set<Int>(), count: graph.count - 1)
                for a in graph.indices {
                    for b in graph[a] where label(a) != label(b) { reduced[label(a)].insert(label(b)) }
                }
                if forbidden(reduced) { return true }
            }
        }
        return false
    }
    return !forbidden(adjacency)
}

func checkPlanar(_ g: Input, _ family: String, _ strategy: String, _ output: JSON) throws {
    let adj = g.vertices.map { v in Set(g.neighbors(v, undirected: true)).subtracting([v]) }
    if strategy == "edgeBound" {
        let edges = adj.reduce(0) { $0 + $1.count } / 2
        let expected = g.count < 3 || edges <= 3 * g.count - 6
        let actual = try output.decode(Bool.self)
        try require(actual == expected, "incorrect planar edge bound", expected, actual)
        return
    }
    let planar = isPlanar(adj)
    if strategy == "leftRight" || strategy == "eulerFormula" {
        let actual = try output.decode(Bool.self)
        try require(actual == planar, "incorrect planarity decision", planar, actual)
        return
    }
    if family == "drawing" {
        let coords = try output.decode([[Double]?]?.self)
        try require((coords != nil) == planar, "incorrect drawing existence", planar, coords != nil)
        guard let coords else { return }
        let p = coords.compactMap { $0 }
        try require(
            coords.count == g.count && p.count == g.count && p.allSatisfy { $0.count == 2 && $0.allSatisfy(\.isFinite) },
            "missing vertex coordinates",
            g.count,
            coords
        )
        try require(Set(p).count == g.count, "overlapping vertices", "distinct coordinates", p)
        let edges = g.vertices.flatMap { v in adj[v].filter { $0 > v }.map { [v, $0] } }
        func side(_ a: Int, _ b: Int, _ c: Int) -> Double {
            (p[b][0] - p[a][0]) * (p[c][1] - p[a][1]) - (p[b][1] - p[a][1]) * (p[c][0] - p[a][0])
        }
        for e in edges {
            for v in g.vertices where !e.contains(v) {
                let between = (0 ..< 2).allSatisfy { i in
                    (min(p[e[0]][i], p[e[1]][i]) ... max(p[e[0]][i], p[e[1]][i])).contains(p[v][i])
                }
                try require(side(e[0], e[1], v) != 0 || !between, "vertex lies on another edge", "disjoint", v, ["edge": json(e)])
            }
        }
        for pair in edges.combinations(ofCount: 2) {
            let a = pair[0]
            let b = pair[1]
            if Set(a).isDisjoint(with: b) {
                let crosses = side(a[0], a[1], b[0]) * side(a[0], a[1], b[1]) < 0 && side(b[0], b[1], a[0]) * side(b[0], b[1], a[1]) < 0
                try require(!crosses, "drawing has crossing edges", "disjoint interiors", pair)
            }
        }
        return
    }
    let r = try output.decode(Embedding.self)
    try require((r.rotation != nil) == planar, "incorrect planarity decision", planar, r.rotation != nil)
    if let rot = r.rotation {
        try require(rot.count == g.count, "missing vertex rotations", g.count, rot.count)
        for v in g.vertices {
            try require(rot[v].sorted() == adj[v].sorted(), "rotation does not preserve incidences", adj[v].sorted(), rot[v], ["vertex": json(v)])
        }
        // Face boundaries are the orbits of (u,v) -> (v, successor of u around v).
        var visited = Set<[Int]>()
        var faces = adj.filter(\.isEmpty).count
        for v in g.vertices {
            for w in adj[v] where !visited.contains([v, w]) {
                faces += 1
                var a = v
                var b = w
                while visited.insert([a, b]).inserted {
                    let i = rot[b].firstIndex(of: a)!
                    (a, b) = (b, rot[b][(i + 1) % rot[b].count])
                }
            }
        }
        let characteristic = g.count - adj.reduce(0) { $0 + $1.count } / 2 + faces
        try require(characteristic == 2 * g.components().count, "rotation fails planar embedding check", 2 * g.components().count, characteristic)
    } else {
        var certificate = Array(repeating: Set<Int>(), count: g.count)
        guard let edges = r.edges, let branches = r.branches else { throw Usage("missing obstruction") }
        for e in edges {
            try require(
                e.count == 2 && e.allSatisfy(g.vertices.contains) && adj[e[0]].contains(e[1]) && !certificate[e[0]].contains(e[1]),
                "invalid certificate edge",
                "distinct original edge",
                e
            )
            certificate[e[0]].insert(e[1])
            certificate[e[1]].insert(e[0])
        }
        let branch = g.vertices.filter { !certificate[$0].isEmpty && certificate[$0].count != 2 }
        try require(branches.sorted() == branch, "wrong branch vertices", branch, branches)
        for v in g.vertices where certificate[v].count == 2 {
            let n = Array(certificate[v])
            let a = n[0]
            let b = n[1]
            try require(!certificate[a].contains(b), "invalid subdivided certificate", "distinct segment", n)
            certificate[a].remove(v)
            certificate[b].remove(v)
            certificate[v].removeAll()
            certificate[a].insert(b)
            certificate[b].insert(a)
        }
        let clique = branch.count == 5 && branch.allSatisfy { certificate[$0].count == 4 }
        let bipartite =
            branch.count == 6 && branch.allSatisfy { certificate[$0].count == 3 }
            && branch.combinations(ofCount: 3).contains { side in
                side.allSatisfy { certificate[$0] == Set(branch).subtracting(side) }
            }
        try require((r.kind == "K5" && clique) || (r.kind == "K33" && bipartite), "certificate does not reduce to the claimed obstruction", r.kind, edges)
    }
}
