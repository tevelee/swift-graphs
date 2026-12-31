#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// A sum of weights that keeps what each addition rounds away.
    @usableFromInline
    struct ExactSum<Weight: AdditiveArithmetic & Comparable>: Comparable {
        // Count whole multiples of the largest finite power of two separately.
        // Two binary values smaller in magnitude than this unit always add to a finite value.
        @usableFromInline var units: Int
        // The remaining parts share no digits and grow in size.
        @usableFromInline var parts: [Weight]

        @inlinable
        init(_ parts: [Weight] = [], units: Int = 0) {
            self.units = units
            self.parts = parts
        }

        @inlinable
        static var unit: Weight? {
            guard let type = Weight.self as? any BinaryFloatingPoint.Type else { return nil }
            return type.greatestFiniteMagnitude.binade as? Weight
        }

        // Removing the leading bit is exact. Do this before adding a new input
        // and after each addition, before combining the next pair of parts.
        @inlinable
        mutating func split(_ value: Weight, at unit: Weight?) -> Weight {
            guard let unit else { return value }
            if value >= unit {
                units += 1
                return value - unit
            }
            if value <= .zero - unit {
                units -= 1
                return value + unit
            }
            return value
        }

        @inlinable
        func adding(_ weight: Weight) -> Self {
            guard weight - weight == .zero else { return Self([weight]) }
            var result = Self(units: units)
            let unit = Self.unit
            var carried = result.split(weight, at: unit)
            for part in parts {
                let sum = carried + part
                guard sum - sum == .zero else { return Self([sum]) }
                let used = sum - carried
                let lost = (carried - (sum - used)) + (part - used)
                if lost != .zero { result.parts.append(lost) }
                carried = result.split(sum, at: unit)
            }
            if carried != .zero { result.parts.append(carried) }
            return result
        }

        @inlinable
        static func == (lhs: Self, rhs: Self) -> Bool {
            !(lhs < rhs) && !(rhs < lhs)
        }

        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool {
            let (left, right) = (lhs.parts.last ?? .zero, rhs.parts.last ?? .zero)
            guard left - left == .zero, right - right == .zero else { return left < right }
            let difference = rhs.parts.reduce(lhs) { $0.adding(.zero - $1) }
            // Only the difference has a remainder here. It cannot outweigh a whole unit.
            if difference.units != rhs.units { return difference.units < rhs.units }
            return (difference.parts.last ?? .zero) < .zero
        }
    }

    /// The cheapest routes by exact sums, or a cycle that lowers its own cost.
    @usableFromInline
    enum ExactRoutes {
        /// The last arc on the route to each reached vertex, after the arcs leading up to it.
        case arrivals([(vertex: Int, arc: Int)])
        /// An arc on a reachable negative cycle.
        case negativeCycle(arc: Int)
    }

    extension RelaxationLabels {
        /// Whether sums of this type can lose digits. Integers keep theirs in `RelaxationDistance`.
        @inlinable
        static var canRound: Bool { !(Weight.zero is any FixedWidthInteger) }

        /// Checks for a negative cycle that the rounded labels can hide. The search
        /// has finished, so every reachable outgoing row is already available.
        @inlinable
        mutating func hiddenCycle<Row: Collection>(
            cancellation: GraphCancellation,
            outgoing: (Int) -> Row,
            destination: (Int) -> Int,
            weight: (Int) -> Weight
        ) -> Int? where Row.Element == Int {
            // A back edge is necessary for a cycle. For a DAG the proof ends here,
            // without evaluating another weight or building any exact sums.
            var seen = Array(repeating: false, count: distances.count)
            var active = seen
            var stack: [(vertex: Int, edges: Row.Iterator)] = []
            var finished: [Int] = []
            var hasCycle = false
            for root in distances.indices {
                guard !cancellation.hasRunOut else { return nil }
                guard distances[root] != nil, !seen[root] else { continue }
                seen[root] = true
                active[root] = true
                stack.append((root, outgoing(root).makeIterator()))
                while !stack.isEmpty {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let index = stack[stack.count - 1].edges.next() else {
                        let vertex = stack.removeLast().vertex
                        active[vertex] = false
                        finished.append(vertex)
                        continue
                    }
                    let next = destination(index)
                    guard next >= 0 else { continue }
                    if active[next] { hasCycle = true }
                    guard !seen[next] else { continue }
                    seen[next] = true
                    active[next] = true
                    stack.append((next, outgoing(next).makeIterator()))
                }
            }
            guard hasCycle else { return nil }

            // In reverse postorder every non-back edge goes forward. Improvements
            // propagate down an entire chain even if the file listed its edges backwards.
            var arcs: [(source: Int, weight: Weight, destination: Int)] = []
            var offsets: [Int] = []
            for vertex in finished.reversed() {
                guard !cancellation.hasRunOut else { return nil }
                for index in outgoing(vertex) {
                    guard !cancellation.hasRunOut else { return nil }
                    let next = destination(index)
                    guard next >= 0 else { continue }
                    guard let cost = cancellation.checkedRead(weight(index)) else { return nil }
                    arcs.append((vertex, cost, next))
                    offsets.append(index)
                }
            }
            // Start every reached vertex at zero. The cost of reaching a cycle
            // cannot then hide it, even when that cost is infinite.
            guard case .negativeCycle(let arc) = untangle(from: finished, along: arcs, repairRoutes: false, cancellation: cancellation) else { return nil }
            return offsets[arc]
        }

        /// Checks for a negative cycle and optionally repairs cyclic predecessor chains.
        ///
        /// Adding 2.7 and taking it away again can leave a label lower than it started, so
        /// a cycle that costs nothing looks worth repeating. Search again with exact sums, which
        /// close only negative cycles, then label each vertex with the rounded cost of its route.
        /// - Returns: `nil` when the task is cancelled.
        @inlinable
        mutating func untangle(
            from sources: some Sequence<Int>,
            along arcs: [(source: Int, weight: Weight, destination: Int)],
            repairRoutes: Bool = true,
            cancellation: GraphCancellation
        ) -> ExactRoutes? {
            var sums = [ExactSum<Weight>?](repeating: nil, count: distances.count)
            var arrivals = Array(repeating: -1, count: distances.count)
            var changed = Array(repeating: -1, count: distances.count)
            for source in sources {
                guard !cancellation.hasRunOut else { return nil }
                sums[source] = ExactSum()
                changed[source] = 0
            }

            // A route visits each vertex once. An improvement in a later pass needs a negative cycle,
            // and exact sums leave one among the arrivals.
            for pass in 1 ... distances.count + 1 {
                var improved = false
                for (index, arc) in arcs.enumerated() {
                    guard !cancellation.hasRunOut else { return nil }
                    guard arc.source >= 0, arc.destination >= 0, changed[arc.source] >= pass - 1, let start = sums[arc.source] else { continue }
                    let offer = start.adding(arc.weight)
                    if let previous = sums[arc.destination], previous <= offer { continue }
                    sums[arc.destination] = offer
                    arrivals[arc.destination] = index
                    changed[arc.destination] = pass
                    improved = true
                }
                guard improved else { break }
                // Doubling the gap keeps these walks cheaper than the passes between them.
                guard pass & (pass - 1) == 0 || pass >= distances.count else { continue }
                let cycle = Self.predecessorCycle(vertexCount: arrivals.count, cancellation: cancellation) { vertex in
                    arrivals[vertex] < 0 ? nil : arcs[arrivals[vertex]].source
                }
                if let cycle { return .negativeCycle(arc: arrivals[cycle]) }
            }

            // Keep the original route and tie choices if we only needed a cycle check.
            guard repairRoutes else { return .arrivals([]) }
            guard let routes = relabel(from: sources, along: arcs, arrivals: arrivals, cancellation: cancellation) else { return nil }
            return .arrivals(routes)
        }

        /// Labels each vertex with the rounded cost of its route, and lists the last arc of each route
        /// after the arcs leading up to it.
        /// - Returns: `nil` when the task is cancelled.
        @inlinable
        mutating func relabel(
            from sources: some Sequence<Int>,
            along arcs: [(source: Int, weight: Weight, destination: Int)],
            arrivals: [Int],
            cancellation: GraphCancellation
        ) -> [(vertex: Int, arc: Int)]? {
            self = Self(vertexCount: distances.count, sources: sources)
            var routes: [(vertex: Int, arc: Int)] = []
            var listed = Array(repeating: false, count: distances.count)
            for vertex in distances.indices {
                var route: [Int] = []
                var current = vertex
                while !listed[current], arrivals[current] >= 0 {
                    guard !cancellation.hasRunOut else { return nil }
                    listed[current] = true
                    route.append(arrivals[current])
                    current = arcs[arrivals[current]].source
                }
                for index in route.reversed() {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let start = distances[arcs[index].source] else { continue }
                    record(start + Distance(arcs[index].weight), at: arcs[index].destination, along: index)
                    routes.append((arcs[index].destination, index))
                }
            }
            return routes
        }

        /// Finds a vertex whose predecessors lead back to it.
        @inlinable
        static func predecessorCycle(vertexCount: Int, cancellation: GraphCancellation, predecessor: (Int) -> Int?) -> Int? {
            // Mark each vertex once. Reaching this walk's own mark means a cycle.
            var marks = Array(repeating: -1, count: vertexCount)
            for vertex in 0 ..< vertexCount {
                var current = vertex
                while marks[current] == -1 {
                    guard !cancellation.hasRunOut, let next = predecessor(current) else { break }
                    marks[current] = vertex
                    current = next
                }
                if marks[current] == vertex { return current }
            }
            return nil
        }
    }
#endif
