#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import HeapModule

    /// Plans a round trip over all arcs between the vertices 0 ..< n.
    ///
    /// Such a trip exists without repetition if every vertex can be left as often as it is entered. So it first repeats the cheapest
    /// paths between vertices where that is not the case.
    @usableFromInline
    struct TourPlanner<Cost: AdditiveArithmetic & Comparable> {
        @usableFromInline typealias Arc = (source: Int, destination: Int, cost: Cost)

        @usableFromInline var arcs: [Arc] = []
        @usableFromInline var rows: [[Int]]
        /// The opposite direction of each arc, for streets that go both ways.
        @usableFromInline var twins: [Int]?

        @inlinable
        init(vertexCount: Int) { rows = Array(repeating: [], count: vertexCount) }

        @inlinable
        mutating func addArc(from source: Int, to destination: Int, cost: Cost) {
            rows[source].append(arcs.count)
            arcs.append((source, destination, cost))
        }

        @inlinable
        func tour(from start: Int, _ cancellation: GraphCancellation) -> (arcs: [Int], repeated: [Int], isOptimal: Bool)? {
            guard isConnected(from: start) else { return nil }
            let repeated: [Int]
            var isOptimal = true
            // Each street once, whatever its direction.
            var streets = Array(arcs.indices)
            if let twins {
                streets.removeAll { twins[$0] < $0 }
                let odd = oddVertices(streets)
                isOptimal = odd.count <= 16
                repeated = pathsBetween(odd, isExact: isOptimal, cancellation)
            } else {
                repeated = balancingPaths(cancellation)
            }
            guard !cancellation.hasRunOut else { return nil }
            return (circuit(from: start, over: streets + repeated), repeated, isOptimal)
        }

        /// Whether a trip can reach every arc and come back.
        @inlinable
        func isConnected(from start: Int) -> Bool {
            var backward = [[Int]](repeating: [], count: rows.count)
            for arc in arcs { backward[arc.destination].append(arc.source) }
            let forward = rows.map { $0.map { arcs[$0].destination } }
            return [forward, backward].allSatisfy { links in
                var isReached = [Bool](repeating: false, count: rows.count)
                isReached[start] = true
                var waiting = [start]
                while let vertex = waiting.popLast() {
                    for next in links[vertex] where !isReached[next] {
                        isReached[next] = true
                        waiting.append(next)
                    }
                }
                return arcs.allSatisfy { isReached[$0.source] && isReached[$0.destination] }
            }
        }

        /// Follows unused arcs until it is back, and inserts further rounds where arcs are left (Hierholzer).
        @inlinable
        func circuit(from start: Int, over streets: [Int]) -> [Int] {
            var exits = [[(arc: Int, street: Int)]](repeating: [], count: rows.count)
            for (street, arc) in streets.enumerated() {
                exits[arcs[arc].source].append((arc, street))
                if let twin = twins?[arc], twin != arc { exits[arcs[twin].source].append((twin, street)) }
            }
            var isUsed = [Bool](repeating: false, count: streets.count)
            var active: [(vertex: Int, arrival: Int?)] = [(start, nil)]
            var circuit: [Int] = []
            while let (vertex, arrival) = active.last {
                if let (arc, street) = exits[vertex].popLast() {
                    guard !isUsed[street] else { continue }
                    isUsed[street] = true
                    active.append((arcs[arc].destination, arc))
                } else {
                    active.removeLast()
                    if let arrival { circuit.append(arrival) }
                }
            }
            return circuit.reversed()
        }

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

        // MARK: - Streets that go both ways

        @inlinable
        func oddVertices(_ streets: [Int]) -> [Int] {
            var degrees = [Int](repeating: 0, count: rows.count)
            for street in streets {
                degrees[arcs[street].source] += 1
                degrees[arcs[street].destination] += 1
            }
            return degrees.indices.filter { !degrees[$0].isMultiple(of: 2) }
        }

        /// Joins the vertices in pairs. Repeating the paths gives each of them one more street.
        @inlinable
        func pathsBetween(_ odd: [Int], isExact: Bool, _ cancellation: GraphCancellation) -> [Int] {
            guard !odd.isEmpty else { return [] }
            let isOdd = Set(odd)
            var costs: [[Cost]] = []
            for vertex in odd {
                guard !cancellation.hasRunOut else { return [] }
                var left = isOdd.count
                let found = search(from: vertex) { vertex in
                    if isOdd.contains(vertex) { left -= 1 }
                    return left == 0
                }
                costs.append(odd.map { found.costs[$0] ?? .zero })
            }
            let pairing = VertexPairing(costs: costs)
            let pairs = isExact ? pairing.exact(Array(odd.indices)) : pairing.approximate { cancellation.hasRunOut }
            return pairs.flatMap { pair -> [Int] in
                let (start, end) = (odd[pair.0], odd[pair.1])
                let arrivals = search(from: start) { $0 == end }.arrivals
                var path: [Int] = []
                var vertex = end
                while vertex != start, let arc = arrivals[vertex] {
                    path.append(arc)
                    vertex = arcs[arc].source
                }
                return path
            }
        }

        /// Finds cheapest paths until `isDone` returns true for a vertex (Dijkstra).
        @inlinable
        func search(from start: Int, isDone: (Int) -> Bool) -> (costs: [Cost?], arrivals: [Int?]) {
            var costs = [Cost?](repeating: nil, count: rows.count)
            var arrivals = [Int?](repeating: nil, count: rows.count)
            costs[start] = .zero
            var queue: Heap = [Arrival(vertex: start, cost: .zero)]
            while let next = queue.popMin() {
                guard costs[next.vertex] == next.cost else { continue }
                if isDone(next.vertex) { break }
                for index in rows[next.vertex] {
                    let arc = arcs[index]
                    let cost = next.cost + arc.cost
                    if let known = costs[arc.destination], known <= cost { continue }
                    costs[arc.destination] = cost
                    arrivals[arc.destination] = index
                    queue.insert(Arrival(vertex: arc.destination, cost: cost))
                }
            }
            return (costs, arrivals)
        }

        // MARK: - One-way streets

        /// Sends extra trips from vertices with too few exits to vertices with too few entries, as a flow with the lowest cost.
        ///
        /// Each round adds the cheapest path, which can also take back earlier trips. Potentials keep all costs nonnegative.
        @inlinable
        func balancingPaths(_ cancellation: GraphCancellation) -> [Int] {
            // How many more arcs enter a vertex than leave it.
            var excess = [Int](repeating: 0, count: rows.count)
            var entries = [[Int]](repeating: [], count: rows.count)
            for (index, arc) in arcs.enumerated() {
                excess[arc.source] -= 1
                excess[arc.destination] += 1
                entries[arc.destination].append(index)
            }
            var flow = [Int](repeating: 0, count: arcs.count)
            var potentials = [Cost](repeating: .zero, count: rows.count)
            while !cancellation.hasRunOut {
                var costs = [Cost?](repeating: nil, count: rows.count)
                var arrivals = [(arc: Int, isForward: Bool)?](repeating: nil, count: rows.count)
                var queue: Heap<Arrival> = []
                for vertex in excess.indices where excess[vertex] > 0 {
                    costs[vertex] = .zero
                    queue.insert(Arrival(vertex: vertex, cost: .zero))
                }
                var end: Int?
                while let next = queue.popMin() {
                    guard costs[next.vertex] == next.cost else { continue }
                    if excess[next.vertex] < 0 {
                        end = next.vertex
                        break
                    }
                    func reach(_ vertex: Int, for price: Cost, over arc: Int, isForward: Bool) {
                        let cost = next.cost + price
                        if let known = costs[vertex], known <= cost { return }
                        costs[vertex] = cost
                        arrivals[vertex] = (arc, isForward)
                        queue.insert(Arrival(vertex: vertex, cost: cost))
                    }
                    let here = potentials[next.vertex]
                    for index in rows[next.vertex] {
                        let arc = arcs[index]
                        reach(arc.destination, for: difference(arc.cost + here, potentials[arc.destination]), over: index, isForward: true)
                    }
                    for index in entries[next.vertex] where flow[index] > 0 {
                        let arc = arcs[index]
                        reach(arc.source, for: difference(here, arc.cost + potentials[arc.source]), over: index, isForward: false)
                    }
                }
                guard let end, let length = costs[end] else { break }
                for vertex in potentials.indices { potentials[vertex] += min(costs[vertex] ?? length, length) }

                var path: [(arc: Int, isForward: Bool)] = []
                var vertex = end
                while let step = arrivals[vertex] {
                    path.append(step)
                    vertex = step.isForward ? arcs[step.arc].source : arcs[step.arc].destination
                }
                let amount = path.reduce(min(excess[vertex], -excess[end])) { $1.isForward ? $0 : min($0, flow[$1.arc]) }
                for step in path { flow[step.arc] += step.isForward ? amount : -amount }
                excess[vertex] -= amount
                excess[end] += amount
            }
            return flow.indices.flatMap { Array(repeating: $0, count: flow[$0]) }
        }

        /// Rounding can make a difference slightly negative that is zero.
        @inlinable
        func difference(_ a: Cost, _ b: Cost) -> Cost { a > b ? a - b : .zero }
    }

    /// Joins vertices in pairs at a low total cost.
    @usableFromInline
    struct VertexPairing<Cost: AdditiveArithmetic & Comparable> {
        @usableFromInline let costs: [[Cost]]

        @inlinable
        init(costs: [[Cost]]) { self.costs = costs }

        @inlinable
        func cost(of pairs: [(Int, Int)]) -> Cost { pairs.reduce(.zero) { $0 + costs[$1.0][$1.1] } }

        /// Extends the cheapest pairs for each set of members by one more pair.
        @inlinable
        func exact(_ members: [Int]) -> [(Int, Int)] {
            let sets = 1 << members.count
            var best = [Cost?](repeating: nil, count: sets)
            var partners = [(Int, Int)](repeating: (0, 0), count: sets)
            best[0] = .zero
            for set in 0 ..< sets - 1 {
                guard let cost = best[set] else { continue }
                // The first missing member needs a partner in any case.
                let first = (~set).trailingZeroBitCount
                for second in first + 1 ..< max(first + 1, members.count) where set & (1 << second) == 0 {
                    let total = cost + costs[members[first]][members[second]]
                    let extended = set | 1 << first | 1 << second
                    if let known = best[extended], known <= total { continue }
                    best[extended] = total
                    partners[extended] = (first, second)
                }
            }
            var pairs: [(Int, Int)] = []
            var set = sets - 1
            while set != 0 {
                let (first, second) = partners[set]
                pairs.append((members[first], members[second]))
                set ^= 1 << first | 1 << second
            }
            return pairs
        }

        /// Joins the nearest vertices first. Then it finds the best pairs for one pair and its nearest others, until that no longer helps.
        @inlinable
        func approximate(isInterrupted: () -> Bool = { false }) -> [(Int, Int)] {
            var candidates: [(Int, Int)] = []
            for first in costs.indices { for second in first + 1 ..< costs.count { candidates.append((first, second)) } }
            candidates.sort { costs[$0.0][$0.1] < costs[$1.0][$1.1] }
            var isPaired = [Bool](repeating: false, count: costs.count)
            var pairs: [(Int, Int)] = []
            for (first, second) in candidates where !isPaired[first] && !isPaired[second] {
                isPaired[first] = true
                isPaired[second] = true
                pairs.append((first, second))
            }
            // Rounding could let two solutions replace each other forever, so the number of rounds has a limit.
            for _ in 0 ..< 10 {
                var hasImproved = false
                for index in pairs.indices {
                    guard !isInterrupted() else { return pairs }
                    let (first, second) = pairs[index]
                    let distances = pairs.map { pair in
                        min(min(costs[first][pair.0], costs[first][pair.1]), min(costs[second][pair.0], costs[second][pair.1]))
                    }
                    let near = [index] + pairs.indices.filter { $0 != index }.sorted { distances[$0] < distances[$1] }.prefix(4)
                    let current = near.map { pairs[$0] }
                    let better = exact(current.flatMap { [$0.0, $0.1] })
                    guard cost(of: better) < cost(of: current) else { continue }
                    for (slot, pair) in zip(near, better) { pairs[slot] = pair }
                    hasImproved = true
                }
                if !hasImproved { break }
            }
            return pairs
        }
    }
#endif
