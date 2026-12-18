import Algorithms
import VerificationEngine
import VerificationModel

func checkHamiltonian(_ input: Input, _ strategy: String, _ output: JSON) throws {
    let graph = strategy == "undirected" ? input.withFlippedIncidences : input
    let vertices = Array(input.vertices)
    var adjacent = Array(repeating: Array(repeating: false, count: input.count), count: input.count)
    for edge in graph.edges { adjacent[edge.source][edge.target] = true }

    // One permutation scan answers all four queries, including the loop needed to close a singleton.
    var path = false
    var cycle = false
    var from = false
    var between = false
    for order in vertices.permutations() {
        guard let first = order.first, let last = order.last,
            zip(order, order.dropFirst()).allSatisfy({ adjacent[$0][$1] })
        else { continue }
        path = true
        if adjacent[last][first] { cycle = true }
        if first == input.order.first {
            from = true
            if last == input.order.last { between = true }
        }
        if cycle && between { break }
    }

    func check(_ route: Route?, _ name: String, exists: Bool, closed: Bool = false, start: Int? = nil, end: Int? = nil) throws {
        try require((route != nil) == exists, "incorrect hamilton \(name) existence", exists, route != nil)
        guard let route else { return }
        let visits = closed ? Array(route.vertices.dropLast()) : route.vertices
        try require(visits.sorted() == vertices, "Hamiltonian witness must visit each vertex once", vertices, visits)
        _ = try routeCost(graph, route, from: start ?? route.source, to: closed ? route.source : end ?? route.destination)
    }

    if strategy == "path" || strategy == "cycle" {
        let closed = strategy == "cycle"
        return try check(output.decode(Route?.self), strategy, exists: closed ? cycle : path, closed: closed)
    }

    let report = try output.decode(HamiltonianReport.self)
    let outgoing = vertices.map { u in vertices.filter { v in u != v && adjacent[u][v] }.count }
    let incoming = vertices.map { v in vertices.filter { u in u != v && adjacent[u][v] }.count }
    let dirac = input.count >= 3 && vertices.allSatisfy { 2 * min(outgoing[$0], incoming[$0]) >= input.count }
    let ore =
        input.count >= 3
        && vertices.allSatisfy { u in
            vertices.allSatisfy { v in u == v || adjacent[u][v] || outgoing[u] + incoming[v] >= input.count }
        }
    try require(report.dirac == dirac, "incorrect Dirac condition", dirac, report.dirac)
    try require(report.ore == ore, "incorrect Ore condition", ore, report.ore)
    try require(report.hasPath == path, "incorrect hybrid path decision", path, report.hasPath)
    try require(report.hasCycle == cycle, "incorrect hybrid cycle decision", cycle, report.hasCycle)
    try require(report.heuristicPath == path, "incorrect heuristic path decision", path, report.heuristicPath)
    try require(report.heuristicCycle == cycle, "incorrect heuristic cycle decision", cycle, report.heuristicCycle)
    for (name, walks) in [("backtracking", report.backtracking), ("heuristic", report.heuristic), ("ordered", report.ordered)] {
        try check(walks.path, "\(name) path", exists: path)
        try check(walks.cycle, "\(name) cycle", exists: cycle, closed: true)
        try check(walks.from, "\(name) fixed start", exists: from, start: input.order.first)
        try check(walks.between, "\(name) fixed endpoints", exists: between, start: input.order.first, end: input.order.last)
    }
    try require(report.rereads.isEmpty, "Hamiltonian query reopened a single-pass input", [] as [String], report.rereads)
}
