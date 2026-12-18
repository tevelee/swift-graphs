import VerificationEngine
import VerificationModel

func checkMatching(_ g: Input, _ strategy: String, _ r: Pairs) throws {
    try checkPairs(g, strategy, r)
    try require(r.vertices == Array(g.vertices), "wrong matching vertices", Array(g.vertices), r.vertices)
    try require(r.members == r.edges, "wrong matching edge list", r.edges, r.members)

    var outgoing = [[MatchingStep]](repeating: [], count: g.count)
    var incoming = outgoing
    var lookup = [[MatchingStep?]](repeating: Array(repeating: nil, count: g.count), count: g.count)
    for (position, id) in r.edges.enumerated() {
        let arc = g.edges[id]
        for (u, v) in [(arc.source, arc.target), (arc.target, arc.source)] {
            let step = MatchingStep(edge: id, position: position, source: u, destination: v)
            outgoing[u].append(step)
            incoming[v].append(step)
            lookup[u][v] = step
        }
    }
    try require(r.outgoing == outgoing, "wrong outgoing matching incidences", outgoing, r.outgoing)
    try require(r.incoming == incoming, "wrong incoming matching incidences", incoming, r.incoming)
    try require(r.lookup == lookup, "wrong matching edge lookup", lookup, r.lookup)
    let none: [Int] = []
    try require(r.acceptedAlternatives.isEmpty, "accepted unselected parallel edge", none, r.acceptedAlternatives)
}

func checkPairs(_ g: Input, _ strategy: String, _ r: Pairs) throws {
    try require(r.partners.count == g.count, "missing partner entries", g.count, r.partners.count)
    var matched = Set<Int>()
    for id in r.edges {
        try require(g.edges.indices.contains(id), "unknown matching edge", Array(g.edges.indices), id)
        let e = g.edges[id]
        try require(
            e.source != e.target && !matched.contains(e.source) && !matched.contains(e.target)
                && r.partners[e.source] == e.target && r.partners[e.target] == e.source,
            "matching edges disagree with partners",
            "disjoint edges with reciprocal partners",
            r,
            ["edge ID": json(id)]
        )
        matched.formUnion([e.source, e.target])
    }
    try require(matched == Set(g.vertices.filter { r.partners[$0] != nil }), "missing matched edge", matched.sorted(), r.partners)

    if strategy == "hopcroftKarp" {
        // König's theorem gives a separate cardinality check for bipartite graphs.
        let cover = g.subsets.filter { mask in g.edges.allSatisfy { g.contains(mask, $0.source) || g.contains(mask, $0.target) } }
            .map(\.nonzeroBitCount).min()!
        try require(r.size == cover && r.edges.count == cover, "nonmaximum matching", cover, r)
        return
    }

    let best = matchingOptimum(g, maximizing: strategy == "hungarianMaximizing")
    try require(r.size == best.size && r.edges.count == best.size, "nonmaximum matching", best.size, r)
    if strategy != "blossom" {
        try require(g.cost(r.edges) == best.weight, "nonoptimal assignment cost", best.weight, g.cost(r.edges))
    }
}

/// At most eight vertices give at most 256 sets of covered endpoints. For a fixed
/// set, every future edge has the same eligibility regardless of earlier pairings.
private func matchingOptimum(_ g: Input, maximizing: Bool) -> (size: Int, weight: Double) {
    var costs = [Double?](repeating: nil, count: g.subsets.count)
    costs[0] = 0
    for edge in g.edges where edge.source != edge.target {
        let endpoints = (1 << edge.source) | (1 << edge.target)
        for mask in g.subsets where mask & endpoints == 0 {
            guard let cost = costs[mask] else { continue }
            let candidate = cost + Double(edge.weight)
            let next = mask | endpoints
            if let previous = costs[next] {
                costs[next] = maximizing ? max(previous, candidate) : min(previous, candidate)
            } else {
                costs[next] = candidate
            }
        }
    }

    var best = (size: 0, weight: 0.0)
    for mask in g.subsets {
        guard let weight = costs[mask] else { continue }
        let size = mask.nonzeroBitCount / 2
        if size > best.size || (size == best.size && (maximizing ? weight > best.weight : weight < best.weight)) {
            best = (size, weight)
        }
    }
    return best
}
