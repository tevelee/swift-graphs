import Algorithms
import VerificationEngine
import VerificationModel

func reduce(_ operation: GraphOperation, _ original: Input, _ failure: Observation, evaluate: (Input) throws -> Observation) throws -> Reduction<Input> {
    var result = Reduction(input: original, observation: failure)
    guard let issue = failure.issue, !issue.process else {
        result.status = "original input; probe did not return a semantic output"
        return result
    }
    let profile = operation.profile
    let family = operation.family
    let op = operation.id
    var required = Set(issue.pair ?? [])
    required.formUnion(original.sources ?? [])
    required.formUnion(original.goals ?? [])
    if profile.query != .allPairs {
        if let s = original.source { required.insert(s) }
        if (["path", "paths", "flow"].contains(family) && profile.query != .multiGoal) || op == "search/astar" || op == "distance/bfsFiltered",
            let t = original.target
        {
            required.insert(t)
        }
    }
    func retainedVertices(_ vs: [Int]) -> [Int]? {
        guard required.isSubset(of: vs), profile.query != .allPairs || !vs.isEmpty, profile.layout != .ring || vs.count >= 3 else { return nil }
        guard profile.layout == .bipartite else { return vs }

        // Reassign even and odd IDs independently, preserving order within each side.
        let left = vs.filter { $0.isMultiple(of: 2) }
        let right = vs.filter { !$0.isMultiple(of: 2) }
        guard left.count == right.count || left.count == right.count + 1 else { return nil }
        return vs.indices.map { $0.isMultiple(of: 2) ? left[$0 / 2] : right[$0 / 2] }
    }
    func induced(_ vs: [Int], _ ids: [Int]) -> [Int] {
        ids.filter { vs.contains(original.edges[$0].source) && vs.contains(original.edges[$0].target) }
    }
    func attempt(_ vs: [Int], _ ids: [Int]) throws -> Bool {
        let ranks = vs.map { original.order[$0] }.sorted()
        let edges = ids.map { id in
            var e = original.edges[id]
            e.source = vs.firstIndex(of: e.source)!
            e.target = vs.firstIndex(of: e.target)!
            return e
        }
        func endpoint(_ old: Int?) -> Int? { old.flatMap { vs.firstIndex(of: $0) ?? (vs.isEmpty ? nil : 0) } }
        var input = Input(
            count: vs.count,
            edges: edges,
            order: vs.map { ranks.firstIndex(of: original.order[$0])! },
            source: endpoint(original.source),
            target: endpoint(original.target),
            parameter: original.parameter
        )
        input.sources = original.sources?.compactMap { vs.firstIndex(of: $0) }
        input.goals = original.goals?.compactMap { vs.firstIndex(of: $0) }
        input.heuristic = original.heuristic.map { h in vs.map { h[$0] } }
        input.grid = original.grid.map { grid in GridLayout(width: grid.width, cells: vs.map { grid.cells[$0] }) }
        guard (try? input.validate(for: operation)) != nil else { return false }
        result.probes += 1
        let observation = try evaluate(input)
        guard let diff = observation.issue else { return false }
        if diff.process { throw ReductionInterrupted() }
        guard diff.rule == issue.rule, diff.pair?.compactMap({ vs.indices.contains($0) ? vs[$0] : nil }) == issue.pair,
            (diff.actual == .null) == (issue.actual == .null), (diff.expected == .null) == (issue.expected == .null)
        else { return false }
        result.input = input
        result.observation = observation
        return true
    }
    var vertices = Array(original.vertices)
    var edges = Array(original.edges.indices)
    do {
        if vertices.count + edges.count <= 9 {
            result.status = "smallest by vertex count, then edge count, among valid deletions of this input"
            for n in 0 ... vertices.count {
                let subsets = vertices.combinations(ofCount: n).compactMap(retainedVertices)
                for m in 0 ... edges.count {
                    if n == vertices.count && m == edges.count { return result }
                    for vs in subsets {
                        for ids in induced(vs, edges).combinations(ofCount: m) {
                            if try attempt(vs, ids) { return result }
                        }
                    }
                }
            }
        } else {
            var changed = true
            while changed {
                changed = false
                var candidates = vertices.compactMap { v -> ([Int], [Int])? in
                    guard let vs = retainedVertices(vertices.filter { $0 != v }) else { return nil }
                    return (vs, induced(vs, edges))
                }
                candidates += edges.map { id in (vertices, edges.filter { $0 != id }) }
                for (vs, ids) in candidates {
                    if result.probes == 128 {
                        result.status = "128-probe deletion budget reached"
                        return result
                    }
                    if try attempt(vs, ids) {
                        vertices = vs
                        edges = ids
                        changed = true
                        break
                    }
                }
            }
            result.status = "no single valid vertex or edge deletion preserves the observed failure"
        }
    } catch is ReductionInterrupted { result.status = "reduction incomplete because a candidate probe did not complete" }
    return result
}
private struct ReductionInterrupted: Error {}

/// Simplify generated scalar data before deletion minimization. Replays always start from their saved values.
func simplifyValues(_ operation: GraphOperation, _ input: Input, _ original: Observation, evaluate: (Input) throws -> Observation) throws -> Reduction<Input> {
    var result = Reduction(input: input, observation: original)
    guard let issue = original.issue, !issue.process else { return result }
    func attempt(_ candidate: Input) throws {
        guard candidate != result.input && result.probes < 96 else { return }
        guard (try? candidate.validate(for: operation)) != nil else { return }
        if operation.profile.weights == .finiteSigned,
            candidate.vertices.contains(where: { candidate.distances(from: $0, arcs: candidate.edges).negativeCycle })
        {
            return
        }
        result.probes += 1
        let observed = try evaluate(candidate)
        if let other = observed.issue, other.rule == issue.rule, other.pair == issue.pair,
            (other.expected == .null) == (issue.expected == .null), (other.actual == .null) == (issue.actual == .null)
        {
            result.input = candidate
            result.observation = observed
        }
    }
    var candidate = result.input
    candidate.parameter = 0
    try attempt(candidate)
    candidate = result.input
    candidate.order = Array(input.vertices)
    try attempt(candidate)
    for key in [\Input.sources, \Input.goals] {
        for i in (result.input[keyPath: key] ?? []).indices.reversed() {
            candidate = result.input
            candidate[keyPath: key]?.remove(at: i)
            try attempt(candidate)
        }
    }
    for i in (input.heuristic ?? []).indices {
        candidate = result.input
        candidate.heuristic?[i] = 0
        try attempt(candidate)
    }
    for i in input.edges.indices {
        for key in [\Arc.weight, \Arc.capacity] {
            let value = result.input.edges[i][keyPath: key]
            for simpler in [0, value.signum(), value / 2] where simpler.magnitude < result.input.edges[i][keyPath: key].magnitude {
                candidate = result.input
                candidate.edges[i][keyPath: key] = simpler
                try attempt(candidate)
            }
        }
    }
    return result
}
