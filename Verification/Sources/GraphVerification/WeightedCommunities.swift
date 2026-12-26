import VerificationEngine
import VerificationModel

/// Recount all arcs for each possible partition. With resolution parameter / 2,
/// multiplying Q by twice the squared total strength keeps comparisons integral.
private struct Objective {
    let input: Input
    let total: Int64

    init(_ input: Input) {
        self.input = input
        total = input.edges.reduce(0) { $0 + Int64($1.weight) }
    }

    func score(_ labels: [Int]) -> Int64 {
        var internalWeight: Int64 = 0
        var outgoing = Array(repeating: Int64(0), count: input.count)
        var incoming = outgoing
        for edge in input.edges {
            let from = labels[edge.source]
            let to = labels[edge.target]
            let weight = Int64(edge.weight)
            if from == to { internalWeight += weight }
            outgoing[from] += weight
            incoming[to] += weight
        }
        let expected = input.vertices.reduce(Int64(0)) { $0 + outgoing[$1] * incoming[$1] }
        return 2 * total * internalWeight - Int64(input.parameter) * expected
    }

    func modularity(_ labels: [Int]) -> Double {
        total == 0 ? 0 : Double(score(labels)) / Double(2 * total * total)
    }

    /// The best communities for these vertices to join together, or none if they should stay.
    func improvements(for unit: [Int], in labels: [Int]) -> [Int] {
        var neighbors: Set<Int> = []
        for edge in input.edges where edge.weight > 0 {
            if unit.contains(edge.source) { neighbors.insert(labels[edge.target]) }
            if unit.contains(edge.target) { neighbors.insert(labels[edge.source]) }
        }
        let current = score(labels)
        var best = current
        var choices: [Int] = []
        for target in neighbors.sorted() {
            var next = labels
            for vertex in unit { next[vertex] = target }
            let candidate = score(next)
            if candidate > best {
                choices = [target]
                best = candidate
            } else if candidate == best && best > current {
                choices.append(target)
            }
        }
        return choices
    }
}

func checkWeightedCommunities(_ input: Input, _ strategy: String, _ result: WeightedCommunities) throws {
    try input.partition(result.groups)
    let listing = input.vertices.sorted { input.order[$0] < input.order[$1] }
    let byDegree = strategy == "largestDegreeFirst"
    let visits =
        byDegree
        ? listing.sorted { input.neighbors($0, undirected: true).count > input.neighbors($1, undirected: true).count }
        : Array(input.vertices)
    let strengths = listing.flatMap { v in input.edges.indices.filter { input.edges[$0].source == v } }
    let reads = [1] + Array(repeating: byDegree ? 1 : 0, count: input.count) + Array(repeating: 1, count: input.count)
    try require(result.reads == reads, "incorrect community input reads", reads, result.reads)
    try require(result.visits == visits, "incorrect community visit order", visits, result.visits)
    try require(result.strengths == strengths, "incorrect strength reads", strengths, result.strengths)
    let objective = Objective(input)
    var events = result.events[...]
    var labels = input.order
    var phase = 0
    // Single vertices move first. Once they settle, each community moves as one unit.
    var units = visits.map { [$0] }
    while true {
        try require(events.first == .start(phase), "missing community phase", phase, events.first)
        events.removeFirst()
        let previous = labels
        for unit in units {
            let choices = objective.improvements(for: unit, in: labels)
            func witness(_ target: Int? = nil) -> [String: JSON] {
                var details = ["phase": json(phase), "vertices": json(unit), "labels": json(labels), "score before": json(objective.score(labels))]
                if let target, input.vertices.contains(target) {
                    var proposed = labels
                    for vertex in unit { proposed[vertex] = target }
                    details["score after"] = json(objective.score(proposed))
                }
                return details
            }
            if case .move(unit[0], let target) = events.first {
                try require(choices.contains(target), "non-improving or suboptimal community move", choices, target, witness(target))
                for vertex in unit {
                    let move = WeightedCommunities.Event.move(vertex: vertex, community: target)
                    try require(events.first == move, "community split while joining another", move, events.first, witness(target))
                    labels[vertex] = target
                    events.removeFirst()
                }
            } else {
                try require(choices.isEmpty, "missed improving community move", choices, events.first, witness())
            }
        }
        let score = objective.modularity(labels)
        let completed: Bool
        if case .finish(phase, let reported) = events.first {
            completed = approximately(score, reported)
        } else {
            completed = false
        }
        try require(completed, "incorrect community iteration", WeightedCommunities.Event.finish(phase: phase, modularity: score), events.first)
        events.removeFirst()
        if previous == labels {
            let communities = Dictionary(grouping: listing) { labels[$0] }
            let isLinked = input.edges.contains { $0.weight > 0 && labels[$0.source] != labels[$0.target] }
            guard communities.count < units.count, isLinked else { break }
            var remaining = communities
            units = units.compactMap { remaining.removeValue(forKey: labels[$0[0]]) }
            phase += 1
            continue
        }
        let improved: Bool
        if case .improvement(let value) = events.first {
            improved = approximately(value, score)
        } else {
            improved = false
        }
        try require(improved, "incorrect community improvement", score, events.first)
        events.removeFirst()
        phase += 1
    }
    try require(events.isEmpty, "events after community convergence", 0, events.count)
    let groups = Dictionary(grouping: listing) { labels[$0] }.values.sorted { input.order[$0[0]] < input.order[$1[0]] }
    try require(result.groups == groups, "incorrect saved communities", groups, result.groups)
    let expected = objective.modularity(labels)
    try require(approximately(result.modularity, expected), "incorrect directed modularity", expected, result.modularity)
}
