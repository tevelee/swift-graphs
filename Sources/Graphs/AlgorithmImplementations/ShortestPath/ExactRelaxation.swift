#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// A sum of weights that keeps what each addition rounds away.
    @usableFromInline
    struct ExactSum<Weight: AdditiveArithmetic & Comparable>: Comparable {
        // The parts share no digits and grow in size, so the last one decides the sign.
        @usableFromInline var parts: [Weight]

        @inlinable init(_ parts: [Weight] = []) { self.parts = parts }

        @inlinable
        func adding(_ weight: Weight) -> Self {
            var result = Self()
            var carried = weight
            for part in parts {
                let sum = carried + part
                guard sum - sum == .zero else { return Self([sum]) }
                let used = sum - carried
                let lost = (carried - (sum - used)) + (part - used)
                if lost != .zero { result.parts.append(lost) }
                carried = sum
            }
            if carried != .zero { result.parts.append(carried) }
            return result
        }

        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool {
            let (left, right) = (lhs.parts.last ?? .zero, rhs.parts.last ?? .zero)
            guard left - left == .zero, right - right == .zero else { return left < right }
            let difference = rhs.parts.reduce(lhs) { $0.adding(.zero - $1) }
            return (difference.parts.last ?? .zero) < .zero
        }
    }

    /// The cheapest routes by exact sums, or a cycle that lowers its own cost.
    @usableFromInline
    enum ExactRoutes<Vertex> {
        /// The last arc on the route to each reached vertex, after the arcs leading up to it.
        case arrivals([(vertex: Vertex, arc: Int)])
        /// An arc on a reachable negative cycle.
        case negativeCycle(arc: Int)
    }

    extension RelaxationLabels {
        /// Whether sums of this type can lose digits. Integers keep theirs in `RelaxationDistance`.
        @inlinable
        static var canRound: Bool { !(Weight.zero is any FixedWidthInteger) }

        /// Decides whether predecessors that lead back to themselves form a negative cycle.
        ///
        /// Adding 2.7 and taking it away again can leave a label lower than it started, so
        /// a cycle that costs nothing looks worth repeating. Search again with exact sums, which
        /// close only negative cycles, then label each vertex with the rounded cost of its route.
        /// - Returns: `nil` when the task is cancelled.
        @inlinable
        mutating func untangle(
            from sources: some Sequence<Vertex>,
            along arcs: [(source: Vertex, weight: Weight, destination: Vertex)],
            cancellation: GraphCancellation
        ) -> ExactRoutes<Vertex>? {
            var vertices: [Vertex] = []
            var indices: [Vertex: Int] = [:]
            for vertex in costs.keys {
                guard !cancellation.hasRunOut else { return nil }
                indices[vertex] = vertices.count
                vertices.append(vertex)
            }
            var ends: [(source: Int, destination: Int)?] = []
            for arc in arcs {
                guard !cancellation.hasRunOut else { return nil }
                if let source = indices[arc.source], let destination = indices[arc.destination] {
                    ends.append((source, destination))
                } else {
                    ends.append(nil)
                }
            }

            var sums = [ExactSum<Weight>?](repeating: nil, count: vertices.count)
            var arrivals = [Int?](repeating: nil, count: vertices.count)
            var changed = [Int](repeating: -1, count: vertices.count)
            for source in sources {
                guard !cancellation.hasRunOut else { return nil }
                guard let index = indices[source] else { continue }
                sums[index] = ExactSum()
                changed[index] = 0
            }

            // A route visits each vertex once. An improvement in a later pass needs a negative cycle,
            // and exact sums leave one among the arrivals.
            for pass in 1 ... vertices.count + 1 {
                var improved = false
                for (index, arc) in arcs.enumerated() {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let (source, destination) = ends[index], changed[source] >= pass - 1, let start = sums[source] else { continue }
                    let offer = start.adding(arc.weight)
                    if let previous = sums[destination], previous <= offer { continue }
                    sums[destination] = offer
                    arrivals[destination] = index
                    changed[destination] = pass
                    improved = true
                }
                guard improved else { break }
                // Doubling the gap keeps these walks cheaper than the passes between them.
                guard pass & (pass - 1) == 0 || pass >= vertices.count else { continue }
                let cycle = Self.predecessorCycle(among: vertices.indices, cancellation: cancellation) { vertex in
                    arrivals[vertex].flatMap { ends[$0]?.source }
                }
                if let vertex = cycle, let arc = arrivals[vertex] { return .negativeCycle(arc: arc) }
            }

            guard let routes = relabel(vertices, from: sources, along: arcs, ends: ends, arrivals: arrivals, cancellation: cancellation) else { return nil }
            return .arrivals(routes)
        }

        /// Labels each vertex with the rounded cost of its route, and lists the last arc of each route
        /// after the arcs leading up to it.
        /// - Returns: `nil` when the task is cancelled.
        @inlinable
        mutating func relabel(
            _ vertices: [Vertex],
            from sources: some Sequence<Vertex>,
            along arcs: [(source: Vertex, weight: Weight, destination: Vertex)],
            ends: [(source: Int, destination: Int)?],
            arrivals: [Int?],
            cancellation: GraphCancellation
        ) -> [(vertex: Vertex, arc: Int)]? {
            for vertex in vertices {
                guard !cancellation.hasRunOut else { return nil }
                costs[vertex] = .infinite
            }
            for source in sources {
                guard !cancellation.hasRunOut else { return nil }
                costs[source] = .finite(.zero)
            }
            outOfRange = .init()
            var routes: [(vertex: Vertex, arc: Int)] = []
            var listed = [Bool](repeating: false, count: vertices.count)
            for vertex in vertices.indices {
                var route: [(vertex: Int, arc: Int)] = []
                var current = vertex
                while !listed[current], let arc = arrivals[current], let source = ends[arc]?.source {
                    guard !cancellation.hasRunOut else { return nil }
                    listed[current] = true
                    route.append((current, arc))
                    current = source
                }
                for (vertex, arc) in route.reversed() {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let start = distance(to: arcs[arc].source) else { continue }
                    record(start + RelaxationDistance(arcs[arc].weight), at: vertices[vertex])
                    routes.append((vertices[vertex], arc))
                }
            }
            return routes
        }

        /// Finds a vertex whose predecessors lead back to it.
        @inlinable
        static func predecessorCycle<Label: Hashable>(
            among vertices: some Sequence<Label>,
            cancellation: GraphCancellation,
            predecessor: (Label) -> Label?
        ) -> Label? {
            // Mark each vertex once. Reaching this walk's own mark means a cycle.
            var marks: [Label: Int] = [:]
            for (walk, vertex) in vertices.enumerated() {
                var current = vertex
                while marks[current] == nil {
                    guard !cancellation.hasRunOut, let next = predecessor(current) else { break }
                    marks[current] = walk
                    current = next
                }
                if marks[current] == walk { return current }
            }
            return nil
        }
    }
#endif
