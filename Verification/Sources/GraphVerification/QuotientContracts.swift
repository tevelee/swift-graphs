import VerificationEngine
import VerificationModel

func callerGroups(_ g: Input) -> [[Int]] {
    var expected = [[Int]](repeating: [], count: 2 + g.parameter % 3)
    for v in g.vertices {
        let key = g.order[v] % expected.count
        if key != expected.count - 1 { expected[key].append(v) }
    }
    return expected
}

func checkQuotient(_ g: Input, _ strategy: String, _ result: QuotientObservation) throws {
    let groups = result.groups
    if strategy == "partition" {
        let expected = callerGroups(g)
        try require(groups == expected, "wrong caller partition", expected, groups)
    } else {
        try g.partition(groups)
        let expected = g.components(strong: true)
        try require(sortedGroups(groups) == sortedGroups(expected), "incorrect component partition", expected, groups)
    }

    // Sort input IDs by vertex rank and position in the original row. This is
    // independent of both DFS discovery order and the strategy's component keys.
    let ordered = g.edges.indices.sorted { lhs, rhs in
        (g.order[g.edges[lhs].source], lhs) < (g.order[g.edges[rhs].source], rhs)
    }
    var visits: [Int] = []
    var crossings: [QuotientObservation.Link] = []
    for id in ordered {
        let arc = g.edges[id]
        guard let u = groups.firstIndex(where: { $0.contains(arc.source) }),
            let v = groups.firstIndex(where: { $0.contains(arc.target) }), u != v
        else { continue }
        visits.append(id)
        if let position = crossings.firstIndex(where: { $0.source == u && $0.target == v }) {
            crossings[position].edges.append(id)
        } else {
            crossings.append(.init(source: u, target: v, edges: [id]))
        }
    }

    let keys = Array(groups.indices)
    let outgoing = keys.map { u in crossings.filter { $0.source == u }.map(\.target) }
    let incoming = keys.map { v in crossings.filter { $0.target == v }.map(\.source) }
    let links = keys.flatMap { u in crossings.filter { $0.source == u } }
    let canCross = groups.filter { !$0.isEmpty }.count > 1
    func check(_ graph: QuotientObservation.Snapshot, _ name: String, discoversComponents: Bool) throws {
        let context = ["projection": json(name), "groups": json(groups)]
        try require(graph.keys == keys, "wrong quotient keys", keys, graph.keys, context)
        try require(graph.members == groups, "wrong quotient members", groups, graph.members, context)
        try require(graph.links == links, "wrong quotient crossing edges", links, graph.links, context)
        try require(graph.outgoing == outgoing, "wrong outgoing quotient rows", outgoing, graph.outgoing, context)
        try require(graph.incoming == incoming, "wrong incoming quotient rows", incoming, graph.incoming, context)
        try require((0 ... 1).contains(graph.listings), "repeated quotient vertex scan", 1, graph.listings, context)
        if !discoversComponents && !canCross {
            try require(graph.listings == 0, "unnecessary quotient vertex scan", 0, graph.listings, context)
            try require(graph.forward.isEmpty, "invalid quotient row reads", [Int](), graph.forward, context)
        } else {
            let assigned = groups.flatMap { $0 }.sorted()
            let rows = Set(graph.forward)
            try require(
                rows.count == graph.forward.count && rows.isSubset(of: g.vertices) && rows.isSuperset(of: assigned),
                "invalid quotient row reads",
                assigned,
                graph.forward,
                context
            )
        }
        let backward = discoversComponents && strategy == "kosaraju" ? Array(g.vertices) : []
        try require(graph.reverse.sorted() == backward, "invalid reverse quotient row reads", backward, graph.reverse, context)
    }
    try check(result.direct, "direct", discoversComponents: strategy != "partition")
    try check(result.reduced, "reduced", discoversComponents: false)
    let reduced = ["projection": json("reduced"), "groups": json(groups)]
    try require(result.initializations == links.count, "wrong quotient initializations", links.count, result.initializations, reduced)
    try require(result.visits == visits, "wrong quotient reduction order", visits, result.visits, reduced)
}
