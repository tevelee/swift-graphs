// Independent, bounded reference calculations over the original edge list.
extension GraphSpec {
    /// Successors in edge order.
    public func outNeighbors(_ v: Int) -> [Int] { arcs.filter { $0.source == v }.map(\.target) }

    /// Neighbors in either direction.
    public func neighbors(_ v: Int) -> Set<Int> {
        Set(
            arcs.flatMap { arc -> [Int] in
                if arc.source == v { return [arc.target] }
                if arc.target == v { return [arc.source] }
                return []
            }
        )
    }

    /// Minimum hop counts by breadth-first search.
    public func hops(from source: Int) -> [Int?] {
        var depth = [Int?](repeating: nil, count: vertexCount)
        depth[source] = 0
        var queue = [source]
        var cursor = 0
        while cursor < queue.count {
            let v = queue[cursor]
            cursor += 1
            for w in outNeighbors(v) where depth[w] == nil {
                depth[w] = depth[v]! + 1
                queue.append(w)
            }
        }
        return depth
    }

    /// Reflexive transitive closure.
    public var reaches: [[Bool]] {
        var r = vertices.map { a in vertices.map { a == $0 } }
        for arc in arcs { r[arc.source][arc.target] = true }
        for k in vertices { for i in vertices where r[i][k] { for j in vertices where r[k][j] { r[i][j] = true } } }
        return r
    }

    /// Mutual reachability classes.
    public var strongComponents: Set<Set<Int>> {
        let r = reaches
        return Set(vertices.map { v in Set(vertices.filter { r[v][$0] && r[$0][v] }) })
    }

    /// Union–find over the arcs, ignoring direction.
    public var weakComponents: Set<Set<Int>> {
        var parent = Array(vertices)
        func root(_ v: Int) -> Int {
            var v = v
            while parent[v] != v {
                parent[v] = parent[parent[v]]
                v = parent[v]
            }
            return v
        }
        for arc in arcs { parent[root(arc.source)] = root(arc.target) }
        return Set(Dictionary(grouping: vertices, by: root).values.map(Set.init))
    }

    /// A directed cycle exists exactly when some arc closes a loop or lies inside a strong component.
    public var hasDirectedCycle: Bool {
        let r = reaches
        return arcs.contains { $0.source == $0.target || r[$0.target][$0.source] }
    }

    /// Kruskal over the undirected arcs: minimum weight of a spanning forest.
    public var minimumForestWeight: Int {
        var parent = Array(vertices)
        func find(_ v: Int) -> Int {
            var v = v
            while parent[v] != v { v = parent[v] }
            return v
        }
        var total = 0
        for arc in arcs.sorted(by: { $0.weight < $1.weight }) {
            let a = find(arc.source)
            let b = find(arc.target)
            if a != b {
                parent[a] = b
                total += arc.weight
            }
        }
        return total
    }

    /// Membership in a vertex subset encoded as bits.
    public func contains(_ mask: Int, _ v: Int) -> Bool { mask & (1 << v) != 0 }

    /// Smallest directed cut capacity for distinct terminals. Use a wide sum for large capacities.
    public func minimumCutCapacity<Capacity: Comparable & AdditiveArithmetic>(
        from s: Int,
        to t: Int,
        capacity: (Arc) -> Capacity
    ) -> Capacity {
        (0 ..< (1 << vertexCount)).filter { contains($0, s) && !contains($0, t) }.map { mask in
            arcs.filter { contains(mask, $0.source) && !contains(mask, $0.target) }.reduce(Capacity.zero) { $0 + capacity($1) }
        }.min()!
    }

    /// Minimum weight crossing a nontrivial undirected bipartition. Requires at least two vertices.
    public func minimumCutWeight<Weight: Comparable & AdditiveArithmetic>(_ weight: (Arc) -> Weight) -> Weight {
        (1 ..< (1 << (vertexCount - 1))).map { mask in
            arcs.filter { contains(mask, $0.source) != contains(mask, $0.target) }.reduce(Weight.zero) { $0 + weight($1) }
        }.min()!
    }

    /// Every maximal clique of the underlying simple undirected graph, loops ignored.
    public var maximalCliques: Set<Set<Int>> {
        let adjacent = vertices.map { v in neighbors(v).subtracting([v]) }
        var result = Set<Set<Int>>()
        for mask in 1 ..< (1 << vertexCount) {
            let members = vertices.filter { contains(mask, $0) }
            let isClique = members.allSatisfy { v in members.allSatisfy { $0 == v || adjacent[v].contains($0) } }
            let extendable = vertices.contains { v in !contains(mask, v) && members.allSatisfy { adjacent[v].contains($0) } }
            if isClique && !extendable { result.insert(Set(members)) }
        }
        return result
    }

    /// Whether some assignment of two colors gives every arc's endpoints different colors.
    public var isTwoColorable: Bool {
        (0 ..< (1 << vertexCount)).contains { coloring in
            arcs.allSatisfy { (coloring >> $0.source) & 1 != (coloring >> $0.target) & 1 }
        }
    }

    /// Every route from `source` to `target` with at least one edge that visits no vertex twice, as edge
    /// indices. Routes end on first reaching `target`, so from a vertex to itself they are the cycles
    /// through it, as `AllPathsTests` specifies for `allPaths`.
    public func looplessRoutes(from source: Int, to target: Int) -> [[Int]] {
        var routes: [[Int]] = []
        var visited = Set([source])
        var route: [Int] = []
        func extend(_ vertex: Int) {
            for (index, arc) in arcs.enumerated() where arc.source == vertex {
                if arc.target == target {
                    routes.append(route + [index])
                    continue
                }
                guard !visited.contains(arc.target) else { continue }
                visited.insert(arc.target)
                route.append(index)
                extend(arc.target)
                route.removeLast()
                visited.remove(arc.target)
            }
        }
        extend(source)
        return routes
    }

    /// Input IDs whose deletion increases the number of weak components.
    public var bridges: [Int] {
        let baseline = weakComponents.count
        return arcs.indices.filter { id in
            var remaining = self
            remaining.arcs.remove(at: id)
            return remaining.weakComponents.count > baseline
        }
    }
}
