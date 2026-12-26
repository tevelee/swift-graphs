#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import HeapModule

    /// Chooses which links to cut in one strongly connected component.
    ///
    /// Without cycles, the vertices have an order in which every link points forward. So it looks for an order whose backward links
    /// weigh little, and cuts those.
    @usableFromInline
    struct CycleCutter<Weight: AdditiveArithmetic & Comparable> {
        @usableFromInline typealias Link = (vertex: Int, weight: Total)

        /// A sum that counts infinite weights apart, because subtracting infinity from itself gives no number.
        @usableFromInline
        struct Total: AdditiveArithmetic, Comparable {
            @usableFromInline var infinite: Int
            @usableFromInline var finite: Weight

            @inlinable
            init(infinite: Int, finite: Weight) {
                self.infinite = infinite
                self.finite = finite
            }

            @inlinable
            init(_ weight: Weight) {
                self = weight - weight == .zero ? Self(infinite: 0, finite: weight) : Self(infinite: 1, finite: .zero)
            }

            @inlinable
            static var zero: Self { Self(infinite: 0, finite: .zero) }

            @inlinable
            static func + (lhs: Self, rhs: Self) -> Self { Self(infinite: lhs.infinite + rhs.infinite, finite: lhs.finite + rhs.finite) }

            @inlinable
            static func - (lhs: Self, rhs: Self) -> Self { Self(infinite: lhs.infinite - rhs.infinite, finite: lhs.finite - rhs.finite) }

            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool {
                lhs.infinite == rhs.infinite ? lhs.finite < rhs.finite : lhs.infinite < rhs.infinite
            }
        }

        // Parallel edges form one link with their total weight.
        @usableFromInline var outgoing: [[Link]]
        @usableFromInline var incoming: [[Link]]
        @usableFromInline var slots: [Int: (outgoing: Int, incoming: Int)] = [:]

        @inlinable
        init(vertexCount: Int) {
            outgoing = Array(repeating: [], count: vertexCount)
            incoming = outgoing
        }

        /// A number for the link between two vertices.
        @inlinable
        func link(from source: Int, to destination: Int) -> Int { source * outgoing.count + destination }

        @inlinable
        mutating func add(from source: Int, to destination: Int, weight: Weight) {
            var weight = Total(weight)
            if let slot = slots[link(from: source, to: destination)] {
                let sum = outgoing[source][slot.outgoing].weight + weight
                // Finite weights can have an infinite sum.
                weight = Total(sum.finite)
                weight.infinite += sum.infinite
                outgoing[source][slot.outgoing].weight = weight
                incoming[destination][slot.incoming].weight = weight
            } else {
                slots[link(from: source, to: destination)] = (outgoing[source].count, incoming[destination].count)
                outgoing[source].append((destination, weight))
                incoming[destination].append((source, weight))
            }
        }

        /// Returns the numbers of the links to cut.
        @inlinable
        func cut(_ cancellation: GraphCancellation) -> Set<Int> {
            let order = outgoing.count <= 12 ? cheapestOrder() : improved(greedyOrder(cancellation), cancellation)
            return needed(order, cancellation)
        }

        // MARK: - Small components

        /// Extends the cheapest order of each set of vertices by one more vertex.
        @inlinable
        func cheapestOrder() -> [Int] {
            let count = outgoing.count
            let sets = 1 << count
            var costs = [Total?](repeating: nil, count: sets)
            var last = [Int](repeating: 0, count: sets)
            costs[0] = .zero
            for set in 0 ..< sets {
                guard let cost = costs[set] else { continue }
                for vertex in 0 ..< count where set & (1 << vertex) == 0 {
                    // Links back into the set point backward.
                    let total = outgoing[vertex].reduce(cost) { set & (1 << $1.vertex) == 0 ? $0 : $0 + $1.weight }
                    let extended = set | 1 << vertex
                    if let known = costs[extended], known <= total { continue }
                    costs[extended] = total
                    last[extended] = vertex
                }
            }
            var order: [Int] = []
            var set = sets - 1
            while set != 0 {
                order.append(last[set])
                set &= ~(1 << last[set])
            }
            return order.reversed()
        }

        // MARK: - Large components

        @usableFromInline
        struct Candidate: Comparable {
            @usableFromInline var vertex: Int
            @usableFromInline var outgoing: Total
            @usableFromInline var incoming: Total

            @inlinable
            init(vertex: Int, outgoing: Total, incoming: Total) {
                self.vertex = vertex
                self.outgoing = outgoing
                self.incoming = incoming
            }

            /// Compares outgoing minus incoming weight, without the subtraction that an unsigned weight does not allow.
            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool {
                let (left, right) = (lhs.outgoing + rhs.incoming, rhs.outgoing + lhs.incoming)
                return left == right ? lhs.vertex > rhs.vertex : left < right
            }
        }

        /// Puts vertices nothing leads to first and vertices that lead nowhere last. In between, it takes the vertex with the most
        /// outgoing compared to incoming weight (Eades, Lin and Smyth).
        @inlinable
        func greedyOrder(_ cancellation: GraphCancellation) -> [Int] {
            let count = outgoing.count
            var outWeight = outgoing.map { $0.reduce(Total.zero) { $0 + $1.weight } }
            var inWeight = incoming.map { $0.reduce(Total.zero) { $0 + $1.weight } }
            var outDegree = outgoing.map(\.count)
            var inDegree = incoming.map(\.count)
            var isPlaced = [Bool](repeating: false, count: count)
            var candidates = Heap((0 ..< count).map { Candidate(vertex: $0, outgoing: outWeight[$0], incoming: inWeight[$0]) })
            var sources: [Int] = []
            var sinks: [Int] = []
            var head: [Int] = []
            var tail: [Int] = []
            while head.count + tail.count < count, !cancellation.hasRunOut {
                let vertex: Int
                if let sink = sinks.popLast() {
                    guard !isPlaced[sink] else { continue }
                    vertex = sink
                    tail.append(vertex)
                } else if let source = sources.popLast() {
                    guard !isPlaced[source] else { continue }
                    vertex = source
                    head.append(vertex)
                } else {
                    // A changed vertex is in the queue again with its new weights.
                    guard let next = candidates.popMax() else { break }
                    guard !isPlaced[next.vertex], next.outgoing == outWeight[next.vertex], next.incoming == inWeight[next.vertex] else { continue }
                    vertex = next.vertex
                    head.append(vertex)
                }
                isPlaced[vertex] = true
                for link in outgoing[vertex] where !isPlaced[link.vertex] {
                    inWeight[link.vertex] -= link.weight
                    inDegree[link.vertex] -= 1
                    if inDegree[link.vertex] == 0 { sources.append(link.vertex) }
                    candidates.insert(Candidate(vertex: link.vertex, outgoing: outWeight[link.vertex], incoming: inWeight[link.vertex]))
                }
                for link in incoming[vertex] where !isPlaced[link.vertex] {
                    outWeight[link.vertex] -= link.weight
                    outDegree[link.vertex] -= 1
                    if outDegree[link.vertex] == 0 { sinks.append(link.vertex) }
                    candidates.insert(Candidate(vertex: link.vertex, outgoing: outWeight[link.vertex], incoming: inWeight[link.vertex]))
                }
            }
            return head + tail.reversed()
        }

        /// Moves each vertex to its best place in the order, until no move helps.
        @inlinable
        func improved(_ start: [Int], _ cancellation: GraphCancellation) -> [Int] {
            guard start.count == outgoing.count else { return start }
            var order = start
            var positions = places(order)
            // Rounding could let two moves undo each other forever, so the number of rounds has a limit.
            for _ in 0 ..< 10 {
                var hasMoved = false
                for vertex in order.indices {
                    guard !cancellation.hasRunOut else { return order }
                    let links =
                        (outgoing[vertex].map { (position: positions[$0.vertex], weight: $0.weight, leaves: true) }
                        + incoming[vertex].map { (position: positions[$0.vertex], weight: $0.weight, leaves: false) })
                        .sorted { $0.position < $1.position }
                    // At the front, every incoming link points backward. Each neighbor passed changes that.
                    var cost = incoming[vertex].reduce(Total.zero) { $0 + $1.weight }
                    var current = cost
                    var best = (cost: cost, position: -1)
                    for (index, link) in links.enumerated() {
                        cost = link.leaves ? cost + link.weight : cost - link.weight
                        if index + 1 < links.count, links[index + 1].position == link.position { continue }
                        if link.position < positions[vertex] { current = cost }
                        if cost < best.cost { best = (cost, link.position) }
                    }
                    guard best.cost < current else { continue }
                    let old = positions[vertex]
                    let new = best.position < old ? best.position + 1 : best.position
                    move(from: old, to: new, in: &order, updating: &positions)
                    hasMoved = true
                }
                if !hasMoved { break }
            }
            return order
        }

        /// Moves one vertex in the order. Only the vertices that it passes move too, by one place each.
        @inlinable
        func move(from old: Int, to new: Int, in order: inout [Int], updating positions: inout [Int]) {
            // A move can pass every vertex. Opening each array once avoids a uniqueness check per step.
            order.withUnsafeMutableBufferPointer { order in
                positions.withUnsafeMutableBufferPointer { positions in
                    let vertex = order[old]
                    var position = old
                    while position != new {
                        let next = new < old ? position - 1 : position + 1
                        let passed = order[next]
                        order[position] = passed
                        positions[passed] = position
                        position = next
                    }
                    order[new] = vertex
                    positions[vertex] = new
                }
            }
        }

        // MARK: - Result

        /// Puts back every backward link that does not close a cycle, heaviest first, and returns the rest.
        @inlinable
        func needed(_ start: [Int], _ cancellation: GraphCancellation) -> Set<Int> {
            guard start.count == outgoing.count else { return [] }
            var positions = places(start)
            var next = outgoing.indices.map { vertex in outgoing[vertex].map(\.vertex).filter { positions[$0] > positions[vertex] } }
            var previous = incoming.indices.map { vertex in incoming[vertex].map(\.vertex).filter { positions[$0] < positions[vertex] } }
            let backward = outgoing.indices.flatMap { source in
                outgoing[source].filter { positions[$0.vertex] < positions[source] }.map { (source: source, destination: $0.vertex, weight: $0.weight) }
            }
            var needed: Set<Int> = []
            var ahead = Reach(vertexCount: outgoing.count)
            var behind = ahead
            for link in backward.sorted(by: { $0.weight > $1.weight }) {
                guard !cancellation.hasRunOut else { return [] }
                let (first, last) = (positions[link.destination], positions[link.source])
                if last > first {
                    // Look for a way back from both ends. Only vertices between the two can be on it, because every other link
                    // points forward. If there is one, the searches meet after a small part of what each could reach.
                    ahead.restart(at: link.destination)
                    behind.restart(at: link.source)
                    var closesCycle = false
                    while !closesCycle, !(ahead.isFinished && behind.isFinished) {
                        if behind.isFinished || !ahead.isFinished && ahead.vertices.count <= behind.vertices.count {
                            closesCycle = ahead.advance(along: next, meeting: behind) { positions[$0] <= last }
                        } else {
                            closesCycle = behind.advance(along: previous, meeting: ahead) { positions[$0] >= first }
                        }
                    }
                    guard !closesCycle else {
                        needed.insert(self.link(from: link.source, to: link.destination))
                        continue
                    }
                    // Move what leads to the source before what the destination leads to, using the same places.
                    let moved = [behind.vertices, ahead.vertices].flatMap { $0.sorted { positions[$0] < positions[$1] } }
                    for (place, vertex) in zip(moved.map { positions[$0] }.sorted(), moved) { positions[vertex] = place }
                }
                next[link.source].append(link.destination)
                previous[link.destination].append(link.source)
            }
            return needed
        }

        @inlinable
        func places(_ order: [Int]) -> [Int] {
            var positions = order
            for (place, vertex) in order.enumerated() { positions[vertex] = place }
            return positions
        }

        /// A breadth-first search that reuses its memory for the next one.
        @usableFromInline
        struct Reach {
            /// The vertices found, nearest first. It has followed the links of the first `followed` ones.
            @usableFromInline var vertices: [Int] = []
            @usableFromInline var followed = 0
            // The search that last found each vertex. Starting another one forgets them all at once.
            @usableFromInline var searches: [Int]
            @usableFromInline var search = 0

            @inlinable
            init(vertexCount: Int) {
                searches = Array(repeating: 0, count: vertexCount)
            }

            @inlinable
            var isFinished: Bool { followed == vertices.count }

            @inlinable
            mutating func restart(at vertex: Int) {
                search += 1
                searches[vertex] = search
                vertices.removeAll(keepingCapacity: true)
                vertices.append(vertex)
                followed = 0
            }

            /// Follows the links of one more vertex. Returns whether that finds a vertex the other search has found.
            @inlinable
            mutating func advance(along links: [[Int]], meeting other: Reach, where isIncluded: (Int) -> Bool) -> Bool {
                let vertex = vertices[followed]
                followed += 1
                for neighbor in links[vertex] where searches[neighbor] != search && isIncluded(neighbor) {
                    if other.searches[neighbor] == other.search { return true }
                    searches[neighbor] = search
                    vertices.append(neighbor)
                }
                return false
            }
        }
    }
#endif
