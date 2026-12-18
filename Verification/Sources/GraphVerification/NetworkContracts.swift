import Foundation
import VerificationEngine
import VerificationModel

func checkNetworks(_ g: Input, _ family: String, _ strategy: String, _ output: JSON) throws {
    switch family {
        case "components":
            let actual = try output.decode([[Int]].self)
            try g.partition(actual)
            let expected = g.components(strong: ["tarjan", "kosaraju"].contains(strategy))
            try require(sortedGroups(actual) == sortedGroups(expected), "incorrect component partition", expected, actual)
        case "properties", "topology":
            // An arc closes a directed cycle precisely when its target can reach its source.
            let cyclic = g.graph.hasDirectedCycle
            if family == "topology" {
                let result = try output.decode(Topology.self)
                try require(result.cyclic == cyclic, "incorrect cycle decision", cyclic, result.cyclic)
                if !cyclic {
                    try require(result.order.sorted() == Array(g.vertices), "invalid topological permutation", Array(g.vertices), result.order)
                    let ranks = Dictionary(uniqueKeysWithValues: zip(result.order, result.order.indices))
                    for e in g.edges {
                        try require(ranks[e.source]! < ranks[e.target]!, "edge violates topological order", [e.source, e.target], result.order)
                    }
                }
            } else {
                let expected: Bool
                switch strategy {
                    case "bipartite", "bipartiteBFSDirected", "bipartiteDFSDirected": expected = g.bipartite()
                    case "cyclic": expected = cyclic
                    case "connected": expected = g.components().count <= 1
                    default: expected = g.vertices.isEmpty || (g.components().count == 1 && g.edges.count == g.count - 1)
                }
                let actual = try output.decode(Bool.self)
                try require(
                    actual == expected,
                    "incorrect \(strategy) decision",
                    expected,
                    actual,
                    ["self-loop edge IDs": json(g.edges.indices.filter { g.edges[$0].source == g.edges[$0].target })]
                )
            }
        case "articulation":
            let actual = try output.decode([String: [Int]].self)
            let count = g.components().count
            let points = g.vertices.filter { g.components(excluding: [$0]).count > count }
            let bridges = g.graph.bridges
            try require(actual["vertices"]?.sorted() == points, "wrong articulation points", points, actual["vertices"])
            try require(actual["edges"]?.sorted() == bridges, "wrong bridge descriptors", bridges, actual["edges"])
            let members = bridges.flatMap { [2 * $0, 2 * $0 + 1] }
            try require(actual["members"]?.sorted() == members, "wrong bridge membership", members, actual["members"])
        case "forest":
            let result = try output.decode(Forest.self)
            try require(result.vertices.sorted() == Array(g.vertices), "forest omits or repeats vertices", Array(g.vertices), result.vertices)
            try require(result.edges.allSatisfy(g.edges.indices.contains), "unknown forest edge", Array(g.edges.indices), result.edges)
            let selected = result.edges.map { g.edges[$0] }
            let groups = g.components()
            try require(g.withEdges(selected).components() == groups, "forest does not span each component", groups, result.edges)
            try require(selected.count == g.count - groups.count, "selected edges contain a cycle", g.count - groups.count, selected.count)
            // Every minimum forest spans each connected component at every weight threshold.
            for weight in Set(g.edges.map(\.weight)).sorted() {
                let expected = g.withEdges(g.edges.filter { $0.weight <= weight }).components()
                let actual = g.withEdges(selected.filter { $0.weight <= weight }).components()
                try require(expected == actual, "nonminimum forest", expected, actual, ["weight threshold": json(weight)])
            }
            try require(g.cost(result.edges) == result.weight, "wrong forest weight", g.cost(result.edges), result.weight)
            try checkIncidences(g, result)
        case "cut":
            let result = try output.decode(Cut?.self)
            try require((g.count >= 2) == (result != nil), "incorrect cut existence", g.count >= 2, result != nil)
            guard let result else { return }
            try g.partition([result.left, result.right])
            func crossing(_ mask: Int) -> [Int] {
                g.edges.indices.filter { i in
                    let e = g.edges[i]
                    return g.contains(mask, e.source) != g.contains(mask, e.target)
                }
            }
            let ids = crossing(result.left.reduce(0) { $0 | (1 << $1) })
            let optimum = g.graph.minimumCutWeight { Double($0.weight) }
            try require(result.edges.sorted() == ids, "incorrect cut witness", ids, result.edges)
            let members = ids.flatMap { [2 * $0, 2 * $0 + 1] }
            try require(result.members.sorted() == members, "wrong cut membership", members, result.members)
            try require(result.weight == optimum && g.cost(ids) == optimum, "incorrect cut weight", optimum, [result.weight, g.cost(ids)])
        case "matching":
            let r = try output.decode(Pairs.self)
            try require(r.partners.count == g.count, "missing partner entries", g.count, r.partners.count)
            var matched = Set<Int>()
            for id in r.edges {
                try require(g.edges.indices.contains(id), "unknown matching edge", Array(g.edges.indices), id)
                let e = g.edges[id]
                try require(
                    !matched.contains(e.source) && !matched.contains(e.target) && r.partners[e.source] == e.target && r.partners[e.target] == e.source,
                    "matching edges disagree with partners",
                    "disjoint edges with reciprocal partners",
                    r,
                    ["edge ID": json(id)]
                )
                matched.formUnion([e.source, e.target])
            }
            try require(matched == Set(g.vertices.filter { r.partners[$0] != nil }), "missing matched edge", matched.sorted(), r.partners)
            // König's theorem: the maximum bipartite matching has minimum vertex-cover size.
            let optimum = g.subsets.filter { mask in g.edges.allSatisfy { g.contains(mask, $0.source) || g.contains(mask, $0.target) } }
                .map(\.nonzeroBitCount).min()!
            try require(r.size == optimum && r.edges.count == optimum, "nonmaximum matching", optimum, r)
        case "flow": try checkFlow(g, strategy, output.decode(Flow.self))
        default: throw Usage("unknown network contract")
    }
}

private func checkFlow(_ g: Input, _ strategy: String, _ r: Flow) throws {
    let source = g.source!
    let target = g.target!
    try require(r.flows.count == g.edges.count, "missing edge flows", g.edges.count, r.flows.count)
    // Cut capacities and intermediate balances may exceed Int even when the answer fits.
    var net = Array(repeating: Decimal.zero, count: g.count)
    var residual: [(from: Int, to: Int, cost: Decimal)] = []
    var cost = Decimal.zero
    for (i, e) in g.edges.enumerated() {
        let f = r.flows[i]
        try require((0 ... e.capacity).contains(f), "flow exceeds original edge capacity", [0, e.capacity], f, ["edge ID": json(i)])
        net[e.source] += Decimal(f)
        net[e.target] -= Decimal(f)
        if strategy == "minCost" {
            let weight = Decimal(e.weight)
            cost += Decimal(f) * weight
            if f < e.capacity { residual.append((e.source, e.target, weight)) }
            if f > 0 { residual.append((e.target, e.source, -weight)) }
        }
    }
    let cut = g.graph.minimumCutCapacity(from: source, to: target) { Decimal($0.capacity) }
    let demand = strategy == "minCost" && g.parameter != 4 ? Decimal(g.parameter) : nil
    let amount = min(cut, demand ?? cut)
    try require(Decimal(r.value) == amount, "wrong delivered flow", amount, r.value)
    let balance = g.vertices.map { $0 == source ? amount : ($0 == target ? -amount : 0) }
    try require(net == balance, "flow violates conservation", balance, net)
    if strategy == "minCost" {
        let feasible = demand == nil || demand == amount
        try require(r.feasible == feasible, "wrong flow feasibility", feasible, r.feasible)
        try require(r.cost.map { Decimal($0) } == cost, "incorrect flow accounting", cost, r.cost)
        // Start at zero everywhere to detect an improving cycle in any residual component.
        var distances = Array(repeating: Decimal.zero, count: g.count)
        for round in 1 ... g.count {
            let previous = distances
            for edge in residual {
                distances[edge.to] = min(distances[edge.to], previous[edge.from] + edge.cost)
            }
            if distances == previous { break }
            try require(
                round < g.count,
                "nonoptimal flow cost",
                "no improving residual cycle",
                "residual costs still improve after \(round) rounds",
                ["edge flows": json(r.flows)]
            )
        }
    }
}

/// Reconstruct both orientations from the input arcs once the selected links have
/// passed the spanning and optimality checks. Any minimum forest is acceptable.
private func checkIncidences(_ g: Input, _ forest: Forest) throws {
    let selected = Set(forest.edges)
    var members: [Int] = []
    var sources = [Int?](repeating: nil, count: 2 * g.edges.count)
    var destinations = sources
    var outgoing = [[Int]](repeating: [], count: g.count)
    var incoming = outgoing
    var lookup = [[Int?]](repeating: [Int?](repeating: nil, count: g.count), count: g.count)
    for (id, arc) in g.edges.enumerated() where selected.contains(id) {
        for (index, from, to) in [(2 * id, arc.source, arc.target), (2 * id + 1, arc.target, arc.source)] {
            members.append(index)
            sources[index] = from
            destinations[index] = to
            outgoing[from].append(index)
            incoming[to].append(index)
            lookup[from][to] = index
        }
    }

    try require(forest.members.sorted() == members, "wrong forest membership", members, forest.members)
    try require(forest.sources == sources, "wrong forest sources", sources, forest.sources)
    try require(forest.destinations == destinations, "wrong forest destinations", destinations, forest.destinations)
    try require(forest.outgoing.map { $0.sorted() } == outgoing, "wrong outgoing forest incidences", outgoing, forest.outgoing)
    try require(forest.incoming.map { $0.sorted() } == incoming, "wrong incoming forest incidences", incoming, forest.incoming)
    try require(forest.lookup == lookup, "wrong forest edge lookup", lookup, forest.lookup)
}
