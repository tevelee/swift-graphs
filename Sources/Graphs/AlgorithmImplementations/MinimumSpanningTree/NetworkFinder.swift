#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import HeapModule

    /// Looks for a cheap tree between some of the vertices 0 ..< n.
    @usableFromInline
    struct NetworkFinder<Cost: AdditiveArithmetic & Comparable> {
        @usableFromInline var ends: [(Int, Int)] = []
        @usableFromInline var costs: [Cost] = []
        @usableFromInline var rows: [[(neighbor: Int, edge: Int)]]

        @inlinable
        init(vertexCount: Int) { rows = Array(repeating: [], count: vertexCount) }

        @inlinable
        mutating func addEdge(between a: Int, and b: Int, cost: Cost) {
            if a != b {
                rows[a].append((b, ends.count))
                rows[b].append((a, ends.count))
            }
            ends.append((a, b))
            costs.append(cost)
        }

        @inlinable
        func cost(of edges: [Int]) -> Cost { edges.reduce(.zero) { $0 + costs[$1] } }

        @inlinable
        func network(
            connecting places: [Int],
            using strategy: ConnectingNetworkStrategy,
            _ cancellation: GraphCancellation
        ) -> (edges: [Int], isOptimal: Bool)? {
            guard places.count > 1 else { return ([], true) }
            switch strategy.kind {
                case .exact:
                    precondition(places.count <= 12, "The exact strategy connects up to 12 vertices. Use '.approximate' or '.automatic' for more.")
                    return exact(places, cancellation).map { ($0, true) }
                case .automatic where places.count <= 8:
                    return exact(places, cancellation).map { ($0, true) }
                case .automatic, .approximate:
                    return approximate(places, cancellation).map { ($0, false) }
            }
        }

        // MARK: - Search

        @usableFromInline
        struct Arrival: Comparable {
            @usableFromInline var vertex: Int
            @usableFromInline var cost: Cost

            @inlinable
            init(vertex: Int, cost: Cost) {
                self.vertex = vertex
                self.cost = cost
            }

            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.cost == rhs.cost ? lhs.vertex < rhs.vertex : lhs.cost < rhs.cost }
        }

        /// Lowers costs along the edges (Dijkstra). Returns the first vertex for which `isGoal` is true.
        @inlinable
        func spread(_ best: inout [Cost?], isGoal: (Int) -> Bool = { _ in false }, record: (_ vertex: Int, _ edge: Int) -> Void) -> Int? {
            var queue = Heap(best.indices.compactMap { vertex in best[vertex].map { Arrival(vertex: vertex, cost: $0) } })
            while let next = queue.popMin() {
                guard best[next.vertex] == next.cost else { continue }
                if isGoal(next.vertex) { return next.vertex }
                for (neighbor, edge) in rows[next.vertex] {
                    let cost = next.cost + costs[edge]
                    if let known = best[neighbor], known <= cost { continue }
                    best[neighbor] = cost
                    record(neighbor, edge)
                    queue.insert(Arrival(vertex: neighbor, cost: cost))
                }
            }
            return nil
        }

        /// The edges of a cheapest path between two groups of vertices.
        @inlinable
        func path(from sources: Set<Int>, to isGoal: (Int) -> Bool) -> (end: Int, edges: [Int])? {
            var best = [Cost?](repeating: nil, count: rows.count)
            for source in sources { best[source] = .zero }
            var arrival = [Int](repeating: -1, count: rows.count)
            guard let end = spread(&best, isGoal: isGoal, record: { arrival[$0] = $1 }) else { return nil }
            var edges: [Int] = []
            var vertex = end
            while arrival[vertex] >= 0 {
                edges.append(arrival[vertex])
                vertex = other(arrival[vertex], than: vertex)
            }
            return (end, edges)
        }

        @inlinable
        func other(_ edge: Int, than vertex: Int) -> Int { ends[edge].0 == vertex ? ends[edge].1 : ends[edge].0 }

        // MARK: - Exact

        /// For each set of places and each vertex, finds the cheapest tree that contains both (Dreyfus and Wagner).
        ///
        /// Such a tree either arrives over an edge, or joins two trees for parts of the set. The last place is the root.
        @inlinable
        func exact(_ places: [Int], _ cancellation: GraphCancellation) -> [Int]? {
            let root = places[places.count - 1]
            let sets = 1 << (places.count - 1)
            var best = [[Cost?]](repeating: [], count: sets)
            // The edge over which the tree arrives, or the part of the set where two trees meet as -1 - part.
            var origins = [[Int]](repeating: [], count: sets)
            for set in 1 ..< sets {
                guard !cancellation.hasRunOut else { return nil }
                var costs = [Cost?](repeating: nil, count: rows.count)
                var origin = [Int](repeating: -1, count: rows.count)
                if set.nonzeroBitCount == 1 { costs[places[set.trailingZeroBitCount]] = .zero }
                var part = (set - 1) & set
                while part > set ^ part {
                    for vertex in costs.indices {
                        guard let left = best[part][vertex], let right = best[set ^ part][vertex] else { continue }
                        let cost = left + right
                        if let known = costs[vertex], known <= cost { continue }
                        costs[vertex] = cost
                        origin[vertex] = -1 - part
                    }
                    part = (part - 1) & set
                }
                let isLast = set == sets - 1
                _ = spread(&costs, isGoal: { isLast && $0 == root }, record: { origin[$0] = $1 })
                best[set] = costs
                origins[set] = origin
            }
            guard best[sets - 1][root] != nil else { return nil }
            var edges: Set<Int> = []
            var waiting = [(set: sets - 1, vertex: root)]
            while let (set, vertex) = waiting.popLast() {
                let origin = origins[set][vertex]
                if origin >= 0 {
                    edges.insert(origin)
                    waiting.append((set, other(origin, than: vertex)))
                } else if origin < -1 {
                    let part = -1 - origin
                    waiting.append((part, vertex))
                    waiting.append((set ^ part, vertex))
                }
            }
            // Parts can overlap in edges without cost.
            return tidied(edges, places: Set(places))
        }

        // MARK: - Approximate

        @inlinable
        func approximate(_ places: [Int], _ cancellation: GraphCancellation) -> [Int]? {
            let isPlace = Set(places)
            var best: [Int]?
            for start in places.prefix(8) {
                var reached: Set = [start]
                var missing = isPlace.subtracting(reached)
                var edges: Set<Int> = []
                while !missing.isEmpty {
                    // The nearest missing place joins next (Takahashi and Matsuyama).
                    guard !cancellation.hasRunOut, let (end, path) = path(from: reached, to: { missing.contains($0) }) else { return nil }
                    edges.formUnion(path)
                    for edge in path { reached.formUnion([ends[edge].0, ends[edge].1]) }
                    missing.remove(end)
                }
                let network = improved(tidied(edges, places: isPlace), places: isPlace, cancellation)
                if best.map({ cost(of: network) < cost(of: $0) }) ?? true { best = network }
            }
            return best
        }

        /// Takes out one path between junctions or places at a time, and joins both halves again as cheaply as possible.
        @inlinable
        func improved(_ start: [Int], places: Set<Int>, _ cancellation: GraphCancellation) -> [Int] {
            var network = start
            // Rounding could let two networks replace each other forever, so the number of rounds has a limit.
            for _ in 0 ..< 10 {
                var hasImproved = false
                let parts = parts(of: network, places: places)
                var intact = Set(parts)
                for part in parts where intact.contains(part) {
                    guard !cancellation.hasRunOut else { return network }
                    guard let edge = part.first else { continue }
                    let others = Set(network).subtracting([edge])
                    let half = vertices(connectedTo: ends[edge].0, by: others, without: part, places: places)
                    let otherHalf = vertices(connectedTo: ends[edge].1, by: others, without: part, places: places)
                    guard let link = path(from: half, to: { otherHalf.contains($0) }), cost(of: link.edges) < cost(of: Array(part)) else { continue }
                    network = tidied(others.subtracting(part).union(link.edges), places: places)
                    // The new link can end in the middle of a part that is still waiting for its turn.
                    intact = Set(self.parts(of: network, places: places))
                    hasImproved = true
                }
                if !hasImproved { break }
            }
            return network
        }

        /// The vertices on one side of a removed part. Vertices inside the part belong to neither side.
        @inlinable
        func vertices(connectedTo start: Int, by edges: Set<Int>, without part: Set<Int>, places: Set<Int>) -> Set<Int> {
            var seen: Set = [start]
            var waiting = [start]
            var kept: Set<Int> = []
            while let vertex = waiting.popLast() {
                let links = rows[vertex].filter { edges.contains($0.edge) }
                if places.contains(vertex) || links.contains(where: { !part.contains($0.edge) }) { kept.insert(vertex) }
                for link in links where seen.insert(link.neighbor).inserted { waiting.append(link.neighbor) }
            }
            return kept
        }

        /// Splits a network at its places and junctions.
        @inlinable
        func parts(of network: [Int], places: Set<Int>) -> [Set<Int>] {
            var links: [Int: [Int]] = [:]
            for edge in network {
                links[ends[edge].0, default: []].append(edge)
                links[ends[edge].1, default: []].append(edge)
            }
            let isEnd = { (vertex: Int) in places.contains(vertex) || links[vertex]?.count != 2 }
            var used: Set<Int> = []
            var parts: [Set<Int>] = []
            for edge in network where isEnd(ends[edge].0) || isEnd(ends[edge].1) {
                guard used.insert(edge).inserted else { continue }
                var part = [edge]
                var vertex = isEnd(ends[edge].0) ? ends[edge].1 : ends[edge].0
                while !isEnd(vertex), let next = links[vertex]?.first(where: { $0 != part[part.count - 1] }) {
                    used.insert(next)
                    part.append(next)
                    vertex = other(next, than: vertex)
                }
                parts.append(Set(part))
            }
            return parts
        }

        /// Keeps the cheapest tree between the vertices of these edges, and removes ends that are not places.
        @inlinable
        func tidied(_ edges: Set<Int>, places: Set<Int>) -> [Int] {
            var inside: Set<Int> = []
            for edge in edges { inside.formUnion([ends[edge].0, ends[edge].1]) }
            // Edges that the search did not use can be cheaper than those it used.
            let candidates = inside.flatMap { vertex in rows[vertex].filter { $0.neighbor > vertex && inside.contains($0.neighbor) }.map(\.edge) }
            var groups = Dictionary(uniqueKeysWithValues: inside.map { ($0, $0) })
            func group(_ vertex: Int) -> Int {
                var vertex = vertex
                while let next = groups[vertex], next != vertex {
                    groups[vertex] = groups[next]
                    vertex = next
                }
                return vertex
            }
            var links: [Int: Set<Int>] = [:]
            for edge in candidates.sorted(by: { costs[$0] == costs[$1] ? $0 < $1 : costs[$0] < costs[$1] }) {
                let (a, b) = (group(ends[edge].0), group(ends[edge].1))
                guard a != b else { continue }
                groups[a] = b
                links[ends[edge].0, default: []].insert(edge)
                links[ends[edge].1, default: []].insert(edge)
            }
            var loose = links.keys.filter { links[$0]?.count == 1 && !places.contains($0) }
            while let vertex = loose.popLast() {
                guard let edge = links.removeValue(forKey: vertex)?.first else { continue }
                let neighbor = other(edge, than: vertex)
                links[neighbor]?.remove(edge)
                if links[neighbor]?.count == 1, !places.contains(neighbor) { loose.append(neighbor) }
            }
            return Set(links.values.joined()).sorted()
        }
    }
#endif
