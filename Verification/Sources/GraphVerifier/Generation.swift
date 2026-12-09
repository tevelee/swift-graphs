import VerificationModel

/// SplitMix64. Draws and permutations depend only on this algorithm and the run seed.
struct Generator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        return z ^ (z >> 31)
    }

    mutating func draw(_ range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(next() % UInt64(range.count))
    }

    mutating func graph(_ op: String) -> Input {
        let parts = op.split(separator: "/")
        let family = parts[0]
        let strategy = parts[1]
        let endpoints = ["path", "distance", "paths", "search", "traversal", "orbit", "flow"].contains(family) && !multiSource.contains(op)
        let minimum = strategy == "wattsStrogatz" ? 3 : (family == "flow" ? 2 : (endpoints ? 1 : 0))
        let n = draw(minimum ... 7)
        var ranks = Array(0 ..< n)
        for i in ranks.indices.dropFirst().reversed() { ranks.swapAt(i, draw(0 ... i)) }
        let source = endpoints ? draw(0 ... (n - 1)) : nil
        var target = endpoints ? draw(0 ... (n - 1)) : nil
        if let source, family == "flow" { target = (source + draw(1 ... (n - 1))) % n }
        let parameter = draw(0 ... 4)
        var pairs: [[Int]] = []
        if n > 0 && family != "generation" {
            if ["planarity", "drawing", "cliques", "hamilton", "isomorphism"].contains(family) && draw(0 ... 1) == 1 {
                let density = draw(1 ... 4)
                for a in 0 ..< n { for b in (a + 1) ..< n where draw(1 ... 4) <= density { pairs.append([a, b]) } }
            } else {
                for _ in 0 ..< draw(0 ... 14) { pairs.append([draw(0 ... (n - 1)), draw(0 ... (n - 1))]) }
            }
        }
        let signed = ["spfa", "bellmanFord", "johnson", "floydWarshall", "minCost"].contains(strategy)
        let potentials = ranks.map { _ in signed ? draw(-4 ... 4) : 0 }
        var seen = Set<[Int]>()
        var edges: [Arc] = []
        for p in pairs {
            let a = p[0]
            let b = p[1]
            if strategy == "matrix" && !seen.insert(p).inserted { continue }
            if family == "matching" && (a % 2 != 0 || b % 2 != 1) { continue }
            let base = strategy.hasPrefix("negativeCycle") ? draw(-4 ... 4) : draw(0 ... 9)
            edges.append(Arc(source: a, target: b, weight: base + potentials[b] - potentials[a], capacity: family == "flow" ? draw(0 ... 3) : 1))
        }
        var input = Input(count: n, edges: edges, order: ranks, source: source, target: target, parameter: parameter)
        if gridPaths.contains(op) {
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
        if multiSource.contains(op) { input.sources = vertexList(n) }
        if multiGoal.contains(op) { input.goals = vertexList(n) }
        if informed.contains(op) {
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
                if multiGoal.contains(op) { input.goals = [goal] }
                input.edges = [(s, junction, 4), (s, detour, 1), (detour, junction, 1), (junction, goal, 4), (s, goal, 7)].map {
                    Arc(source: $0.0, target: $0.1, weight: $0.2 * unit, capacity: 1)
                }
                if op == "path/astarAdmissible" || op == "path/astarUntilAny" {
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
                input.heuristic = op == "search/astar" || op == "path/astarConsistent" ? bounds : bounds.map { draw(0 ... $0) }
            }
        }
        return input
    }

    private mutating func vertexList(_ count: Int) -> [Int] {
        guard count > 0 else { return [] }
        return (0 ..< draw(0 ... count + 1)).map { _ in draw(0 ... count - 1) }
    }
}

func fingerprint(_ bytes: some Sequence<UInt8>) -> UInt64 {
    bytes.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
}
