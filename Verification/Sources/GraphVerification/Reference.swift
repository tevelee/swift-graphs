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

    func levels(from root: Int, undirected: Bool = false) -> [Int: Int] {
        var spec = graph
        if undirected {
            spec.arcs += edges.map { Arc(source: $0.target, target: $0.source, weight: $0.weight) }
        }
        let depth = spec.hops(from: root)
        var levels: [Int: Int] = [:]
        for vertex in vertices { levels[vertex] = depth[vertex] }
        return levels
    }

    func components(strong: Bool = false, excluding: Set<Int> = []) -> [[Int]] {
        var spec = graph
        if !excluding.isEmpty {
            spec.arcs.removeAll { excluding.contains($0.source) || excluding.contains($0.target) }
        }
        let groups = strong ? spec.strongComponents : spec.weakComponents
        return sortedGroups(groups.filter { $0.isDisjoint(with: excluding) }.map(Array.init))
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

    func distances(from source: Int, arcs: [Arc]) -> (cost: [Double?], negativeCycle: Bool) {
        withEdges(arcs).graph.boundedWalks(from: source) { Double($0.weight) }
    }

    func routes(from source: Int, to target: Int, closed: Bool = false) -> [[Int]] {
        if source == target && !closed { return [[]] }
        return graph.looplessRoutes(from: source, to: target)
    }

    func cost(_ ids: [Int]) -> Double { ids.reduce(0) { $0 + Double(edges[$1].weight) } }

    func partition(_ groups: [[Int]]) throws {
        try require(!groups.contains(where: { $0.isEmpty }), "empty block in partition", "nonempty groups", groups)
        try require(groups.flatMap { $0 }.sorted() == Array(vertices), "partition must cover each vertex exactly once", Array(vertices), groups)
    }

    var subsets: Range<Int> { 0 ..< (1 << count) }
    func contains(_ mask: Int, _ v: Int) -> Bool { graph.contains(mask, v) }

    func bipartite() -> Bool { graph.isTwoColorable }
}

func sortedGroups(_ groups: [[Int]]) -> [[Int]] {
    groups.map { $0.sorted() }.sorted { $0.lexicographicallyPrecedes($1) }
}

func approximately(_ a: Double, _ b: Double) -> Bool {
    abs(a - b) <= max(1e-8, max(abs(a), abs(b)) * 1e-9)
}
