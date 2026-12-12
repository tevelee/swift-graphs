import Algorithms
import VerificationEngine
import VerificationModel

extension Input {
    func neighbors(_ v: Int, undirected: Bool = false) -> [Int] {
        var result: [Int] = []
        for e in edges {
            if e.source == v { result.append(e.target) }
            if undirected && e.target == v { result.append(e.source) }
        }
        return result
    }

    func levels(from root: Int, undirected: Bool = false, excluding: Set<Int> = []) -> [Int: Int] {
        var distances = [root: 0]
        var queue = [root]
        var cursor = 0
        while cursor < queue.count {
            let v = queue[cursor]
            cursor += 1
            for w in neighbors(v, undirected: undirected) where !excluding.contains(w) && distances[w] == nil {
                distances[w] = distances[v]! + 1
                queue.append(w)
            }
        }
        return distances
    }

    func components(strong: Bool = false, excluding: Set<Int> = []) -> [[Int]] {
        var remaining = Set(vertices).subtracting(excluding)
        var groups: [[Int]] = []
        while let root = remaining.min() {
            let reachable = levels(from: root, undirected: !strong, excluding: excluding)
            let group = reachable.keys.filter { !strong || levels(from: $0)[root] != nil }.sorted()
            groups.append(group)
            remaining.subtract(group)
        }
        return groups
    }

    func withEdges(_ arcs: [Arc]) -> Input {
        var other = self
        other.edges = arcs
        return other
    }

    func distancesToGoals(_ goals: [Int]) -> [Double?] {
        let reversed = edges.map { Arc(source: $0.target, target: $0.source, weight: $0.weight, capacity: $0.capacity) }
        let rows = Set(goals).map { distances(from: $0, arcs: reversed).cost }
        return vertices.map { v in rows.compactMap { $0[v] }.min() }
    }

    /// The table after k rounds contains shortest walks of at most k edges.
    /// A strict improvement on round |V| witnesses a reachable negative cycle.
    func distances(from source: Int, arcs: [Arc]) -> (cost: [Double?], negativeCycle: Bool) {
        var cost = [Double?](repeating: nil, count: count)
        cost[source] = 0
        for round in 1 ... count {
            var next = cost
            for e in arcs {
                guard let start = cost[e.source] else { continue }
                let candidate = start + Double(e.weight)
                if candidate < (next[e.target] ?? .infinity) { next[e.target] = candidate }
            }
            if next == cost { return (cost, false) }
            cost = next
            if round == count { return (cost, true) }
        }
        return (cost, false)
    }

    /// Enumerate edge-ID sequences, keeping distinct parallel choices and optional cycles back to the root.
    func routes(from source: Int, to target: Int, closed: Bool = false) -> [[Int]] {
        if source == target && !closed { return [[]] }
        var result: [[Int]] = []
        func visit(_ v: Int, _ seen: Set<Int>, _ path: [Int]) {
            for (id, e) in edges.enumerated() where e.source == v {
                if e.target == target { result.append(path + [id]) } else if !seen.contains(e.target) { visit(e.target, seen.union([e.target]), path + [id]) }
            }
        }
        visit(source, [source], [])
        return result
    }

    func cost(_ ids: [Int]) -> Double { ids.reduce(0) { $0 + Double(edges[$1].weight) } }

    func partition(_ groups: [[Int]]) throws {
        try require(!groups.contains(where: { $0.isEmpty }), "empty block in partition", "nonempty groups", groups)
        try require(groups.flatMap { $0 }.sorted() == Array(vertices), "partition must cover each vertex exactly once", Array(vertices), groups)
    }

    var subsets: Range<Int> { 0 ..< (1 << count) }
    func contains(_ mask: Int, _ v: Int) -> Bool { mask & (1 << v) != 0 }

    func bipartite() -> Bool {
        subsets.contains { mask in edges.allSatisfy { contains(mask, $0.source) != contains(mask, $0.target) } }
    }
}

func sortedGroups(_ groups: [[Int]]) -> [[Int]] {
    groups.map { $0.sorted() }.sorted { $0.lexicographicallyPrecedes($1) }
}

func approximately(_ a: Double, _ b: Double) -> Bool {
    abs(a - b) <= max(1e-8, max(abs(a), abs(b)) * 1e-9)
}
