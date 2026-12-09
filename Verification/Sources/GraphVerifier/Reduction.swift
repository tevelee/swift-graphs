import Algorithms
import VerificationModel

struct Observation {
    let output: JSON?
    let issue: Issue?
}
typealias Evaluate = (String, Input) throws -> Observation

struct Reduction {
    var input: Input
    var observation: Observation
    var probes = 0
    var status = "original input"
}

func reduce(_ op: String, _ original: Input, _ failure: Observation, evaluate: Evaluate) throws -> Reduction {
    var result = Reduction(input: original, observation: failure)
    guard let issue = failure.issue, !issue.process else {
        result.status = "original input; probe did not return a semantic output"
        return result
    }
    let family = String(op.prefix { $0 != "/" })
    var required = Set(issue.pair ?? [])
    required.formUnion(original.sources ?? [])
    required.formUnion(original.goals ?? [])
    if !allPairs.contains(op) {
        if let s = original.source { required.insert(s) }
        if (["path", "paths", "flow"].contains(family) && !multiGoal.contains(op)) || op == "search/astar" || op == "distance/bfsFiltered",
            let t = original.target
        {
            required.insert(t)
        }
    }
    func valid(_ vs: [Int]) -> Bool {
        required.isSubset(of: vs) && (!allPairs.contains(op) || !vs.isEmpty) && (op != "generation/wattsStrogatz" || vs.count >= 3)
            && (family != "matching" || vs.enumerated().allSatisfy { $0.offset % 2 == $0.element % 2 })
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
        result.probes += 1
        let observation = try evaluate(op, input)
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
                let subsets = vertices.combinations(ofCount: n).filter(valid)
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
                    let vs = vertices.filter { $0 != v }
                    return valid(vs) ? (vs, induced(vs, edges)) : nil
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
