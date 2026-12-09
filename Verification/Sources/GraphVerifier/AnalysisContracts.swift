import Algorithms
import VerificationModel

func checkAnalysis(_ g: Input, _ family: String, _ strategy: String, _ output: JSON) throws {
    let vertices = Array(g.vertices)
    switch family {
        case "orbit":
            var visit: [Int] = []
            var v = g.source!
            while !visit.contains(v) {
                visit.append(v)
                v = g.edges.first { $0.source == v }?.target ?? v
            }
            let start = visit.firstIndex(of: v)!
            let expected = [visit, [start, visit.count - start]]
            let actual = try output.decode([[Int]].self)
            try require(actual == expected, "wrong orbit prefix, cycle start or period", expected, actual)
        case "color":
            let r = try output.decode(Coloring.self)
            try require(r.colors.count == g.count && !r.colors.contains(nil), "every vertex needs a color", g.count, r.colors)
            let conflict = g.edges.firstIndex { r.colors[$0.source] == r.colors[$0.target] }
            if let conflict, !g.edges.contains(where: { $0.source == $0.target }) {
                let e = g.edges[conflict]
                try require(
                    false,
                    "improper coloring",
                    "distinct colors on the two endpoints",
                    [r.colors[e.source], r.colors[e.target]],
                    ["edge ID": json(conflict), "endpoints": json([e.source, e.target]), "reported proper": json(r.proper)]
                )
            }
            try require(r.proper == (conflict == nil), "incorrect coloring status", conflict == nil, r.proper)
            try require(r.count == Set(r.colors).count, "incorrect color count", Set(r.colors).count, r.count)
        case "cliques":
            let adj = vertices.map { Set(g.neighbors($0, undirected: true)) }
            let maximal = g.subsets.dropFirst().compactMap { mask -> [Int]? in
                let members = vertices.filter { g.contains(mask, $0) }
                guard members.allSatisfy({ v in members.allSatisfy { $0 == v || adj[v].contains($0) } }),
                    !vertices.contains(where: { v in !g.contains(mask, v) && members.allSatisfy(adj[v].contains) })
                else { return nil }
                return members
            }
            let actual = try output.decode([[Int]].self)
            try require(sortedGroups(actual) == sortedGroups(maximal), "incorrect collection of maximal cliques", maximal, actual)
        case "communities":
            let r = try output.decode(Communities.self)
            try g.partition(r.groups)
            let m = Double(g.edges.count)
            var q = 0.0
            if m > 0 {
                for group in r.groups {
                    let inside = Set(group)
                    let internalEdges = g.edges.filter { inside.contains($0.source) && inside.contains($0.target) }.count
                    let degree = group.reduce(0) { $0 + g.neighbors($1, undirected: true).count }
                    let fraction = Double(degree) / (2 * m)
                    q += Double(internalEdges) / m - fraction * fraction
                }
            }
            try require(approximately(r.modularity, q), "reported modularity differs from the partition", q, r.modularity, ["partition": json(r.groups)])
        case "ordering": try checkOrdering(g, strategy, output.decode([Int].self))
        case "centrality": try checkCentrality(g, strategy, output.decode([Double].self))
        case "euler", "hamilton":
            let closed = strategy == "cycle"
            let exists: Bool
            if family == "euler" {
                let active = vertices.filter { !g.neighbors($0, undirected: true).isEmpty }
                let delta = active.map { v in g.neighbors(v).count - g.edges.filter { $0.target == v }.count }
                let connected = active.first.map { Set(active).isSubset(of: g.levels(from: $0, undirected: true).keys) } ?? !vertices.isEmpty
                exists = connected && (delta.allSatisfy { $0 == 0 } || (!closed && delta.filter { $0 != 0 }.sorted() == [-1, 1]))
            } else {
                exists =
                    !vertices.isEmpty
                    && vertices.permutations().contains { p in
                        let next = Array(p.dropFirst()) + (closed ? [p[0]] : [])
                        return zip(p, next).allSatisfy { g.neighbors($0).contains($1) }
                    }
            }
            let route = try output.decode(Route?.self)
            try require((route != nil) == exists, "incorrect \(family) \(strategy) existence", exists, route != nil)
            if let route {
                try require(
                    vertices.contains(route.source) && vertices.contains(route.destination) && (!closed || route.source == route.destination),
                    "invalid endpoints",
                    "graph vertices, equal for a cycle",
                    [route.source, route.destination]
                )
                _ = try routeCost(g, route, from: route.source, to: route.destination)
                if family == "euler" {
                    try require(route.edges.sorted() == Array(g.edges.indices), "trail must use each original edge once", Array(g.edges.indices), route.edges)
                } else {
                    let visits = closed ? Array(route.vertices.dropLast()) : route.vertices
                    try require(visits.sorted() == vertices, "Hamiltonian witness must visit each vertex once", vertices, visits)
                }
            }
        case "isomorphism":
            func pairs(_ p: [Int]) -> [Int] { g.edges.map { p[$0.source] * g.count + p[$0.target] }.sorted() }
            var other: [Int] = []
            for (i, e) in g.edges.enumerated() {
                if g.parameter == 4 && i == 0 { continue }
                var a = g.order[e.source]
                var b = g.order[e.target]
                if g.parameter == 2 && i == 0 { b = (b + 1) % g.count }
                if g.parameter == 3 { swap(&a, &b) }
                other.append(a * g.count + b)
            }
            other.sort()
            let mapping = try output.decode([Int]?.self)
            if let mapping {
                try require(mapping.sorted() == vertices, "mapping must be a bijection", vertices, mapping)
                try require(pairs(mapping) == other, "mapping changes edge multiplicities", other, pairs(mapping))
            } else {
                let witness = vertices.isEmpty ? [] : vertices.permutations().first { pairs($0) == other }
                try require(witness == nil, "incorrect isomorphism decision", witness, JSON.null)
            }
        case "planarity", "drawing": try checkPlanar(g, family, output)
        case "generation":
            let r = try output.decode(Generated.self)
            try require(r.count == g.count, "wrong generated vertex count", g.count, r.count)
            for e in r.edges {
                try require(e.count == 2 && e.allSatisfy(vertices.contains) && e[0] != e[1], "invalid generated pair", "distinct vertices", e)
            }
            let counts = vertices.map { v in r.edges.filter { $0[0] == v }.count }
            if strategy == "barabasiAlbert" {
                try require(r.edges.allSatisfy { $0[0] > $0[1] }, "new vertex must attach to older vertices", "older targets", r.edges)
                try require(counts == vertices.map { min(2, $0) }, "wrong attachment count", vertices.map { min(2, $0) }, counts)
            } else if strategy == "wattsStrogatz" {
                try require(counts.allSatisfy { $0 == 1 }, "rewiring changed the source degrees", "one per vertex", counts)
                if g.parameter == 0 {
                    let ring = vertices.map { [$0, ($0 + 1) % g.count] }
                    try require(Set(r.edges) == Set(ring), "incorrect unrewired ring", ring, r.edges)
                }
            } else {
                try require(
                    r.edges.allSatisfy { $0[0] < $0[1] } && Set(r.edges).count == r.edges.count,
                    "invalid generated edges",
                    "unique increasing vertex pairs",
                    r.edges
                )
                if g.parameter == 0 || g.parameter == 4 {
                    let wanted = g.parameter == 0 ? 0 : g.count * (g.count - 1) / 2
                    try require(r.edges.count == wanted, "wrong edge count at probability boundary", wanted, r.edges.count)
                }
            }
        default: throw Usage("unknown analysis contract")
    }
}

private func checkOrdering(_ g: Input, _ strategy: String, _ order: [Int]) throws {
    try require(order.sorted() == Array(g.vertices), "ordering must be a permutation", Array(g.vertices), order)
    let removal = Array(order.reversed())
    func degree(_ v: Int) -> Int { g.neighbors(v, undirected: true).count }
    if strategy == "smallestLast" {
        var remaining = Set(g.vertices)
        for (i, v) in removal.enumerated() {
            let degrees = remaining.map { u in (u, g.neighbors(u, undirected: true).filter(remaining.contains).count) }
            let minimum = degrees.map(\.1).min()!
            let eligible = degrees.filter { $0.1 == minimum }.map(\.0).sorted()
            try require(
                eligible.contains(v),
                "did not remove a minimum-degree vertex",
                eligible,
                v,
                ["minimum degree": json(minimum), "chosen degree": json(degrees.first { $0.0 == v }!.1), "removal step (1-based)": json(i + 1)]
            )
            remaining.remove(v)
        }
    } else {
        var offset = 0
        while offset < g.count {
            let levels = g.levels(from: removal[offset], undirected: true)
            let block = Array(removal[offset...].prefix(levels.count))
            try require(Set(block) == Set(levels.keys), "RCM interleaves connected components", levels.keys.sorted(), block)
            let distances = block.map { levels[$0]! }
            try require(distances == distances.sorted(), "RCM violates BFS levels", distances.sorted(), distances)
            let siblings = block.dropFirst().map { v in
                let parent = block.firstIndex { u in levels[u]! + 1 == levels[v]! && g.neighbors(v, undirected: true).contains(u) }!
                return [parent, degree(v)]
            }
            try require(
                siblings == siblings.sorted(by: { $0.lexicographicallyPrecedes($1) }),
                "RCM violates parent or sibling degree order",
                siblings.sorted { $0.lexicographicallyPrecedes($1) },
                siblings
            )
            offset += block.count
        }
    }
}

private func checkCentrality(_ g: Input, _ strategy: String, _ scores: [Double]) throws {
    try require(scores.count == g.count && scores.allSatisfy(\.isFinite), "missing or nonfinite score", g.count, scores)
    var expected = Array(repeating: 0.0, count: g.count)
    switch strategy {
        case "degree": expected = g.vertices.map { Double(g.neighbors($0).count) }
        case "closeness":
            for v in g.vertices {
                let levels = g.levels(from: v)
                let total = levels.values.reduce(0, +)
                if total > 0 && levels.count == g.count { expected[v] = Double(g.count - 1) / Double(total) }
            }
        case "betweenness":
            for a in g.vertices {
                for b in g.vertices where a != b {
                    let paths = g.routes(from: a, to: b)
                    let length = paths.map(\.count).min()
                    let shortest = paths.filter { $0.count == length }
                    for p in shortest {
                        for id in p.dropLast() { expected[g.edges[id].target] += 1 / Double(shortest.count) }
                    }
                }
            }
        default:
            guard g.count > 0 else { return }
            try require(
                scores.allSatisfy { $0 >= 0 } && approximately(scores.reduce(0, +), 1),
                "invalid PageRank distribution",
                "probabilities summing to one",
                scores
            )
            let degrees = g.vertices.map { g.neighbors($0).count }
            let dangling = g.vertices.filter { degrees[$0] == 0 }.reduce(0.0) { $0 + scores[$1] }
            for v in g.vertices {
                let incoming = g.edges.filter { $0.target == v }.reduce(0.0) { $0 + scores[$1.source] / Double(degrees[$1.source]) }
                expected[v] = 0.15 / Double(g.count) + 0.85 * (incoming + dangling / Double(g.count))
            }
    }
    for v in g.vertices {
        try require(approximately(expected[v], scores[v]), "incorrect \(strategy) score", expected[v], scores[v], ["vertex": json(v)])
    }
}
