import VerificationEngine
import VerificationModel

extension Generator {
    package mutating func graph(_ profile: GraphInputProfile) -> Input {
        graph(profile, recipe: GraphRecipe())
    }

    mutating func graph(_ profile: GraphInputProfile, recipe: GraphRecipe) -> Input {
        let n = draw(recipe.vertexCounts(for: profile))
        var ranks = Array(0 ..< n)
        permute(&ranks)

        var source: Int?
        var target: Int?
        if profile.needsEndpoints {
            if recipe.topology != nil {
                source = ranks.first
                target = ranks.last
            } else {
                let start = draw(0 ... (n - 1))
                source = start
                target = draw(0 ... (n - 1))
                if profile.query == .flow { target = (start + draw(1 ... (n - 1))) % n }
            }
        }
        let parameter = draw(recipe.queryLimit?.range ?? 0 ... 4)
        let pairs = recipe.topology.map { $0.edges(on: ranks, using: &self) } ?? randomPairs(n, layout: profile.layout)
        let weights = recipe.weights ?? (profile.weights == .unrestricted ? -4 ... 4 : 0 ... 9)
        let capacities = recipe.capacities ?? 0 ... 3
        let signedPotentials = profile.weights == .finiteSigned && recipe.weights == nil
        let potentials = ranks.map { _ in signedPotentials ? draw(-4 ... 4) : 0 }
        var seen = Set<[Int]>()
        var edges: [Arc] = []
        for p in pairs {
            let a = p[0]
            let b = p[1]
            if profile.layout == .uniqueArcs && !seen.insert(p).inserted { continue }
            if profile.layout == .bipartite && (a % 2 != 0 || b % 2 != 1) { continue }
            let weight = draw(weights) + potentials[b] - potentials[a]
            let capacity = profile.query == .flow ? draw(capacities) : 1
            edges.append(Arc(source: a, target: b, weight: weight, capacity: capacity))
        }
        var input = Input(count: n, edges: edges, order: ranks, source: source, target: target, parameter: parameter)
        // The schedule must recover dependencies even when a successor is listed first.
        if recipe.topology == .dag { permute(&input.order) }
        if profile.layout == .grid { generateGrid(in: &input, weights: recipe.weights ?? 1 ... 6) }
        if profile.query == .multiSource {
            input.sources = recipe.topology == nil ? vertexList(n) : Array(ranks.prefix(1))
        }
        if profile.query == .multiGoal {
            input.goals = recipe.topology == nil ? vertexList(n) : Array(ranks.suffix(1))
        }
        if profile.heuristic != .none {
            generateHeuristic(for: profile, in: &input, allowDetour: recipe.topology == nil && recipe.weights == nil)
        }
        return input
    }

    fileprivate mutating func permute<Element>(_ values: inout [Element]) {
        for i in values.indices.dropFirst().reversed() { values.swapAt(i, draw(0 ... i)) }
    }

    private mutating func randomPairs(_ n: Int, layout: GraphInputProfile.Layout) -> [[Int]] {
        guard n > 0 && layout != .edgeless && layout != .ring else { return [] }
        var pairs: [[Int]] = []
        if layout == .mixedDensity && draw(0 ... 1) == 1 {
            let density = draw(1 ... 4)
            for a in 0 ..< n {
                for b in (a + 1) ..< n where draw(1 ... 4) <= density { pairs.append([a, b]) }
            }
        } else {
            for _ in 0 ..< draw(0 ... 14) { pairs.append([draw(0 ... (n - 1)), draw(0 ... (n - 1))]) }
        }
        return pairs
    }

    private mutating func generateGrid(in input: inout Input, weights: ClosedRange<Int>) {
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
                    input.edges.append(Arc(source: a, target: b, weight: draw(weights), capacity: 1))
                }
            }
        }
    }

    private mutating func generateHeuristic(for profile: GraphInputProfile, in input: inout Input, allowDetour: Bool) {
        let n = input.count
        let ranks = input.order
        if allowDetour && n >= 4 && draw(0 ... 3) == 0 {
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

extension GraphRecipe.Topology {
    fileprivate func edges(on vertices: [Int], using rng: inout Generator) -> [[Int]] {
        func chain(_ vertices: ArraySlice<Int>) -> [[Int]] {
            zip(vertices, vertices.dropFirst()).map { [$0, $1] }
        }
        switch self {
            case .chain:
                return chain(vertices[...])
            case .cycle:
                return chain(vertices[...]) + [[vertices.last!, vertices.first!]]
            case .dag:
                // Choose a hidden topological order, then vary density and edge order.
                // Two arcs per pair fit the 64-edge cap even at eight vertices.
                let density = rng.draw(1 ... 4)
                var arcs: [[Int]] = []
                for i in vertices.indices {
                    for j in 0 ..< i where rng.draw(1 ... 4) <= density {
                        let pair = [vertices[j], vertices[i]]
                        arcs.append(pair)
                        if rng.draw(0 ... 3) == 0 { arcs.append(pair) }
                    }
                }
                rng.permute(&arcs)
                return arcs
            case .diamondWithBypass:
                let start = vertices[0]
                let goal = vertices.last!
                return [[start, vertices[1]], [start, vertices[2]], [vertices[1], goal], [vertices[2], goal], [start, goal]]
            case .disconnected:
                let middle = vertices.count / 2
                return chain(vertices[..<middle]) + chain(vertices[middle...])
            case .edgeless:
                return []
            case .parallelEdges:
                let pair = [vertices.first!, vertices.last!]
                return [pair, pair]
        }
    }
}
