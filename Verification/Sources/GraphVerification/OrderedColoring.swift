import VerificationEngine
import VerificationModel

func checkOrderedColoring(_ input: Input, _ strategy: String, _ result: OrderedColoring) throws {
    let listing = input.vertices.sorted { input.order[$0] < input.order[$1] }
    let order: [Int]
    switch strategy {
        case "sorted":
            order = Array(input.vertices)
        case "largestDegreeFirst":
            order = listing.sorted { input.neighbors($0, undirected: true).count > input.neighbors($1, undirected: true).count }
        case "smallestLast":
            order = smallestLast(input, listing)
        case "reverseCuthillMcKee":
            order = reverseCuthillMcKee(input, listing)
        default:
            throw Issue(rule: "unknown ordering", expected: json("registered strategy"), actual: json(strategy))
    }
    try require(result.order == order, "incorrect standalone order", order, result.order)
    try require(result.assigned == order, "incorrect assignment order", order, result.assigned)

    var colors = [Int?](repeating: nil, count: input.count)
    var examined: [Int] = []
    for vertex in order {
        examined += input.edges.indices.filter { input.edges[$0].source == vertex }
        let taken = Set(input.neighbors(vertex, undirected: true).compactMap { colors[$0] })
        colors[vertex] = (0 ... taken.count).first { !taken.contains($0) }
    }
    try require(result.examined == examined, "incorrect incidence trace", examined, result.examined)
    try require(result.colors == colors, "incorrect first-fit colors", colors, result.colors)
    let proper = !input.edges.contains { $0.source == $0.target }
    try require(result.proper == proper, "incorrect ordered coloring status", proper, result.proper)
    try require(result.count == Set(colors).count, "incorrect ordered color count", Set(colors).count, result.count)

    let rows = 2 * input.count
    let ordering = [1] + Array(repeating: strategy == "sorted" ? 0 : 1, count: rows)
    let coloring = Array(repeating: 1, count: rows + 1)
    try require(result.orderReads == ordering, "incorrect ordering reads", ordering, result.orderReads)
    try require(result.colorReads == coloring, "incorrect coloring reads", coloring, result.colorReads)
}

private func smallestLast(_ input: Input, _ listing: [Int]) -> [Int] {
    var remaining = listing
    var removed: [Int] = []
    while !remaining.isEmpty {
        // Count original endpoints afresh, including both ends of a loop.
        var degrees = Array(repeating: 0, count: input.count)
        for edge in input.edges where remaining.contains(edge.source) && remaining.contains(edge.target) {
            degrees[edge.source] += 1
            degrees[edge.target] += 1
        }
        let position = remaining.indices.min { degrees[remaining[$0]] < degrees[remaining[$1]] }!
        removed.append(remaining.remove(at: position))
    }
    return removed.reversed()
}

private func reverseCuthillMcKee(_ input: Input, _ listing: [Int]) -> [Int] {
    // Rank distinct neighbors in outgoing then incoming incidence order.
    let rows = input.vertices.map { vertex in
        let outgoing = input.edges.filter { $0.source == vertex }.map(\.target)
        let incoming = input.edges.filter { $0.target == vertex }.map(\.source)
        var seen: Set<Int> = [vertex]
        return (outgoing + incoming).filter { seen.insert($0).inserted }
    }
    func lowerDegree(_ a: Int, _ b: Int) -> Bool { rows[a].count < rows[b].count }
    func levels(from root: Int, ranked: Bool) -> [Int] {
        var seen: Set<Int> = [root]
        var level = [root]
        var visited: [Int] = []
        while !level.isEmpty {
            visited += level
            level = level.flatMap { ranked ? rows[$0].sorted(by: lowerDegree) : rows[$0] }.filter { seen.insert($0).inserted }
        }
        return visited
    }
    var order: [Int] = []
    for first in listing where !order.contains(first) {
        let start = levels(from: first, ranked: false).min(by: lowerDegree)!
        order += levels(from: start, ranked: true)
    }
    return order.reversed()
}
