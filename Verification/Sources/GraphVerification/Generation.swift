import VerificationEngine
import VerificationModel

extension Generator {
    package mutating func graph(_ profile: GraphInputProfile) -> Input {
        let n = draw(profile.minimumVertices ... 7)
        let endpoints = profile.needsEndpoints
        var ranks = Array(0 ..< n)
        for i in ranks.indices.dropFirst().reversed() { ranks.swapAt(i, draw(0 ... i)) }
        let source = endpoints ? draw(0 ... (n - 1)) : nil
        var target = endpoints ? draw(0 ... (n - 1)) : nil
        if let source, profile.query == .flow { target = (source + draw(1 ... (n - 1))) % n }
        let parameter = draw(0 ... 4)
        var pairs: [[Int]] = []
        if n > 0 && profile.layout != .edgeless && profile.layout != .ring {
            if profile.layout == .mixedDensity && draw(0 ... 1) == 1 {
                let density = draw(1 ... 4)
                for a in 0 ..< n { for b in (a + 1) ..< n where draw(1 ... 4) <= density { pairs.append([a, b]) } }
            } else {
                for _ in 0 ..< draw(0 ... 14) { pairs.append([draw(0 ... (n - 1)), draw(0 ... (n - 1))]) }
            }
        }
        let potentials = ranks.map { _ in profile.weights == .finiteSigned ? draw(-4 ... 4) : 0 }
        var seen = Set<[Int]>()
        var edges: [Arc] = []
        for p in pairs {
            let a = p[0]
            let b = p[1]
            if profile.layout == .uniqueArcs && !seen.insert(p).inserted { continue }
            if profile.layout == .bipartite && (a % 2 != 0 || b % 2 != 1) { continue }
            let base = profile.weights == .unrestricted ? draw(-4 ... 4) : draw(0 ... 9)
            edges.append(Arc(source: a, target: b, weight: base + potentials[b] - potentials[a], capacity: profile.query == .flow ? draw(0 ... 3) : 1))
        }
        var input = Input(count: n, edges: edges, order: ranks, source: source, target: target, parameter: parameter)
        if profile.layout == .grid { generateGrid(in: &input) }
        if profile.query == .multiSource { input.sources = vertexList(n) }
        if profile.query == .multiGoal { input.goals = vertexList(n) }
        if profile.heuristic != .none { generateHeuristic(for: profile, in: &input) }
        return input
    }

    private mutating func generateGrid(in input: inout Input) {
        let n = input.count
        let width = draw(1 ... 4)
        let height = (n + width - 1) / width
        var cells = Array(0 ..< (width * height))
        for i in cells.indices.dropFirst().reversed() { cells.swapAt(i, draw(0 ... i)) }
        input.grid = GridLayout(width: width, cells: Array(cells.prefix(n)))
        input.edges = []
        let density = draw(1 ... 4)
        for a in input.vertices {
            for b in input.vertices {
                let u = cells[a]
                let v = cells[b]
                if abs(u % width - v % width) + abs(u / width - v / width) == 1 && draw(1 ... 4) <= density {
                    input.edges.append(Arc(source: a, target: b, weight: draw(1 ... 6), capacity: 1))
                }
            }
        }
    }

    private mutating func generateHeuristic(for profile: GraphInputProfile, in input: inout Input) {
        let n = input.count
        let ranks = input.order
        if n >= 4 && draw(0 ... 3) == 0 {
            // Two competing arrivals at a junction, a direct bypass and a downstream goal.
            // Permute labels and vary costs so the expensive arrival can be expanded first.
            let s = ranks[0]
            let junction = ranks[1]
            let detour = ranks[2]
            let goal = ranks[3]
            let unit = draw(1 ... 3)
            input.source = s
            input.target = goal
            if profile.query == .multiGoal { input.goals = [goal] }
            input.edges = [(s, junction, 4), (s, detour, 1), (detour, junction, 1), (junction, goal, 4), (s, goal, 7)].map {
                Arc(source: $0.0, target: $0.1, weight: $0.2 * unit, capacity: 1)
            }
            if profile.heuristic == .admissible {
                var estimates = Array(repeating: 0, count: n)
                estimates[detour] = 5 * unit
                input.heuristic = estimates
            }
        }
        if input.heuristic == nil {
            // Clipping the true distance (including infinity) at a constant preserves consistency.
            let cap = draw(1 ... 18)
            let goals = input.goals ?? [input.target!]
            let bounds = input.distancesToGoals(goals).map { Int(min(Double(cap), $0 ?? .infinity)) }
            input.heuristic = profile.heuristic == .consistent ? bounds : bounds.map { draw(0 ... $0) }
        }
    }

    private mutating func vertexList(_ count: Int) -> [Int] {
        guard count > 0 else { return [] }
        return (0 ..< draw(0 ... count + 1)).map { _ in draw(0 ... count - 1) }
    }
}
