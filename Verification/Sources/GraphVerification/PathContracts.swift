import VerificationEngine
import VerificationModel

func routeCost(_ g: Input, _ path: Route, from a: Int, to b: Int) throws -> Double {
    let pair = [a, b]
    try require([path.source, path.destination] == pair, "wrong declared endpoints", pair, [path.source, path.destination], pair: pair)
    try require(
        path.vertices.first == a && path.vertices.last == b,
        "wrong vertex endpoints",
        ["first": a, "last": b],
        path.vertices,
        ["returned edge IDs": json(path.edges)],
        pair: pair
    )
    try require(path.vertices.count == path.edges.count + 1, "path vertex/edge counts disagree", path.edges.count + 1, path.vertices.count, pair: pair)
    for (i, id) in path.edges.enumerated() {
        try require(g.edges.indices.contains(id), "edge descriptor outside input", Array(g.edges.indices), id, pair: pair)
        let e = g.edges[id]
        let ends = Array(path.vertices[i ... i + 1])
        try require(ends == [e.source, e.target], "edge does not join consecutive vertices", ends, [e.source, e.target], ["edge ID": json(id)], pair: pair)
    }
    return g.cost(path.edges)
}

func shortest(_ g: Input, _ entry: DistanceAndPath, from a: Int, to b: Int, optimum: Double?, reportsDistance: Bool) throws {
    do {
        if reportsDistance {
            try require(entry.distance == optimum, "incorrect distance", optimum, entry.distance, pair: [a, b])
        }
        try require((entry.path != nil) == (optimum != nil), "wrong reachability", optimum != nil, entry.path != nil, pair: [a, b])
        if let route = entry.path {
            let cost = try routeCost(g, route, from: a, to: b)
            try require(cost == optimum, "path costs differ", optimum, cost, ["returned route": json(route)], pair: [a, b])
        }
    } catch var issue as Issue {
        if reportsDistance { issue.witness["reported distance"] = json(entry.distance) }
        if let optimum, let ids = g.routes(from: a, to: b).first(where: { g.cost($0) == optimum }) {
            issue.witness["one optimal route"] = .object(["vertices": json([a] + ids.map { g.edges[$0].target }), "edge IDs": json(ids), "cost": json(optimum)])
        } else if optimum == nil {
            issue.witness["reachable vertices"] = json(g.levels(from: a).keys.sorted())
        }
        throw issue
    }
}

func checkPaths(_ g: Input, _ operation: GraphOperation, _ output: JSON) throws {
    let family = operation.family
    let strategy = operation.strategy
    guard let a = g.source, let b = g.target else { throw Usage("missing endpoints") }
    if family == "orbit" {
        var visit: [Int] = []
        var v = a
        while !visit.contains(v) {
            visit.append(v)
            v = g.edges.first { $0.source == v }?.target ?? v
        }
        let start = visit.firstIndex(of: v)!
        let expected = [visit, [start, visit.count - start]]
        let actual = try output.decode([[Int]].self)
        try require(actual == expected, "wrong orbit prefix, cycle start or period", expected, actual)
        return
    }
    if family == "paths" {
        let routes = try output.decode([Route].self)
        let candidates = (strategy == "yen" && a == b) ? [] : g.routes(from: a, to: b, closed: strategy == "all")
        let ids = routes.map(\.edges)
        for route in routes { _ = try routeCost(g, route, from: a, to: b) }
        try require(Set(ids).count == ids.count, "duplicate path", "unique edge sequences", ids)
        let expected = Set(candidates)
        try require(ids.allSatisfy(expected.contains), "non-simple or unrequested path", candidates, ids)
        let costs = candidates.map(g.cost).sorted()
        switch strategy {
            case "all": try require(Set(ids) == expected, "incomplete simple paths", candidates, ids)
            case "shortest":
                let tied = candidates.filter { g.cost($0) == costs.first }
                try require(Set(tied) == Set(ids), "incorrect set of tied shortest paths", tied, ids)
            default:
                let wanted = Array(costs.prefix(g.parameter))
                try require(ids.map(g.cost) == wanted, "incorrect k shortest costs", wanted, ids.map(g.cost))
        }
        return
    }

    if strategy == "savedBellmanFord" || strategy == "savedSPFA" {
        let routes = try output.decode([Route?].self)
        try require(routes.count == g.count, "missing source queries", g.count, routes.count)
        for (start, route) in routes.enumerated() where start != a {
            try require(
                route == nil,
                "saved path accepted a different source",
                JSON.null,
                route,
                ["saved source": json(a), "requested source": json(start), "destination": json(b)]
            )
        }
        let cost = g.distances(from: a, arcs: g.edges).cost[b]
        try shortest(g, DistanceAndPath(distance: nil, path: routes[a]), from: a, to: b, optimum: cost, reportsDistance: false)
        return
    }
    if strategy == "hops" {
        let levels = g.levels(from: a)
        try distanceVector(g, output, a, g.vertices.map { levels[$0].map(Double.init) })
        return
    }
    if operation.profile.query == .multiGoal {
        guard let goals = g.goals else { throw Usage("missing goals") }
        let costs = g.distances(from: a, arcs: g.edges).cost
        let best = goals.compactMap { costs[$0] }.min()
        let path = try output.decode(Route?.self)
        try require((best != nil) == (path != nil), "wrong goal reachability", best != nil, path != nil, ["goals": json(goals)])
        if let path {
            let winners = Set(goals.filter { costs[$0] == best }).sorted()
            try require(
                winners.contains(path.destination),
                "did not reach a cheapest goal",
                winners,
                path.destination,
                ["minimum goal cost": json(best), "goals": json(goals)]
            )
            try shortest(g, DistanceAndPath(distance: nil, path: path), from: a, to: path.destination, optimum: best, reportsDistance: false)
        }
        return
    }

    func row(_ entries: [DistanceAndPath], _ source: Int) throws {
        let costs = g.distances(from: source, arcs: g.edges).cost
        try require(entries.count == g.count, "missing distance entries", g.count, entries.count)
        for (end, entry) in entries.enumerated() {
            try shortest(g, entry, from: source, to: end, optimum: costs[end], reportsDistance: true)
        }
    }
    if operation.profile.query == .allPairs {
        let rows = try output.decode([[DistanceAndPath]].self)
        try require(rows.count == g.count, "missing source in all-pairs result", g.count, rows.count)
        for (v, entries) in rows.enumerated() { try row(entries, v) }
        return
    }
    if ["spfa", "bellmanFord"].contains(strategy) {
        try row(output.decode([DistanceAndPath].self), a)
        return
    }
    let reversed = g.edges.map { Arc(source: $0.target, target: $0.source, weight: $0.weight, capacity: $0.capacity) }
    let arcs = strategy == "undirected" ? g.edges + reversed : (strategy == "reversed" ? reversed : g.edges)
    let ref = g.distances(from: a, arcs: arcs)
    if strategy.hasPrefix("negativeCycle") {
        let decision = try output.decode(Bool.self)
        try require(decision == ref.negativeCycle, "incorrect reachable negative-cycle decision", ref.negativeCycle, decision)
    } else if family == "distance" {
        try distanceVector(g, output, a, ref.cost)
    } else {
        try shortest(g, DistanceAndPath(distance: nil, path: try output.decode(Route?.self)), from: a, to: b, optimum: ref.cost[b], reportsDistance: false)
    }
}

private func distanceVector(_ g: Input, _ output: JSON, _ a: Int, _ wanted: [Double?]) throws {
    let actual = try output.decode([Double?].self)
    try require(actual.count == g.count, "wrong distance vector length", g.count, actual.count)
    for v in g.vertices { try require(wanted[v] == actual[v], "incorrect distance", wanted[v], actual[v], pair: [a, v]) }
}
