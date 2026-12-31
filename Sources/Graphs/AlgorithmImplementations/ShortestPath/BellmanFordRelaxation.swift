#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Numbers vertices in the order they are listed, so that a search can keep its state in arrays.
    ///
    /// Searches that relax an edge many times look up its ends once, when they read the edge.
    @usableFromInline
    struct VertexNumbering<Vertex: Hashable> {
        @usableFromInline var numbers: [Vertex: Int] = [:]
        @usableFromInline var vertices: [Vertex] = []

        @inlinable init() {}

        @inlinable var count: Int { vertices.count }

        @inlinable
        mutating func reserveCapacity(_ count: Int) {
            numbers.reserveCapacity(count)
            vertices.reserveCapacity(count)
        }

        /// Gives the vertex the next number, unless it already has one.
        @inlinable
        mutating func insert(_ vertex: Vertex, cancellation: GraphCancellation) {
            if let number = numbers.updateValue(vertices.count, forKey: vertex) {
                guard !cancellation.hasRunOut else { return }
                numbers[vertex] = number
            } else {
                vertices.append(vertex)
            }
        }

        /// The number of a vertex, or -1 if the graph does not list it.
        @inlinable
        func number(of vertex: Vertex) -> Int { numbers[vertex] ?? -1 }

        /// The number of the vertex that a search starts from, which the graph might not list.
        @inlinable
        mutating func number(ofSource vertex: Vertex, cancellation: GraphCancellation) -> Int? {
            guard let existing = cancellation.checkedRead(numbers[vertex]) else { return nil }
            if let existing { return existing }
            insert(vertex, cancellation: cancellation)
            return cancellation.hasRunOut ? nil : vertices.count - 1
        }
    }

    extension SingleSourceShortestPaths {
        // Signed-cost relaxations are tentative until the whole search finishes.
        @inlinable
        static func interrupted(from source: Vertex) -> Self {
            .init(source: source, distances: [:], predecessors: [:], status: .incomplete)
        }
    }

    /// The best known distance to each vertex and the arc that it came from. Vertices are numbered from zero.
    ///
    /// A distance can leave the range of its type. It stays available for cycle checks and later steps of opposite sign, and only
    /// ``cost(of:)`` treats it as infinite.
    @usableFromInline
    struct RelaxationLabels<Weight: AdditiveArithmetic & Comparable> {
        @usableFromInline typealias Distance = RelaxationDistance<Weight>

        @usableFromInline var distances: [Distance?]
        /// The last arc on the route to each vertex, or -1.
        @usableFromInline var arrivals: [Int]
        @usableFromInline var roundedUp = false

        @inlinable
        init(vertexCount: Int, sources: some Sequence<Int>) {
            distances = Array(repeating: nil, count: vertexCount)
            arrivals = Array(repeating: -1, count: vertexCount)
            for source in sources { distances[source] = .zero }
        }

        @inlinable
        func cost(of vertex: Int) -> Cost<Weight> { distances[vertex]?.cost ?? .infinite }

        /// The distance to a vertex over an arc that starts at the given distance, or `nil` if the known one is at least as good.
        @inlinable
        mutating func improvement(from start: Distance, to destination: Int, weight: Weight, cancellation: GraphCancellation) -> Distance? {
            let candidate = start + Distance(weight)
            guard !cancellation.hasRunOut else { return nil }
            // Settled labels rule out a negative cycle only if d[v] <= d[u] + weight
            // holds without rounding on every edge. Subtracting the larger operand
            // from a finite rounded sum recovers the smaller one plus the rounding
            // error. Check both orders, since either operand can be larger.
            if !roundedUp, Weight.self is any BinaryFloatingPoint.Type {
                // A strictly worse rounded sum cannot beat the previous representable label.
                if let previous = distances[destination], previous < candidate { return nil }
                let sum = candidate.value
                roundedUp = sum - start.value > weight || sum - weight > start.value || sum - sum != .zero
            }
            if let previous = distances[destination], previous <= candidate { return nil }
            return cancellation.hasRunOut ? nil : candidate
        }

        @inlinable
        mutating func record(_ distance: Distance, at vertex: Int, along arc: Int) {
            distances[vertex] = distance
            arrivals[vertex] = arc
        }

        /// Relaxes the given starting distances. An edge that still improves its
        /// destination after V − 1 passes witnesses a reachable negative cycle.
        /// If sums can round, that edge or a cycle of predecessors only suggests one.
        ///
        /// An arc with a negative number at either end changes nothing.
        @inlinable
        mutating func relax<Edge>(
            cancellation: GraphCancellation,
            vertexCount: Int,
            along arcs: [(source: Int, edge: Edge, destination: Int)],
            weight: (Edge) -> Weight,
            examined: (Edge) -> Void = { _ in },
            relaxed: (Edge, Cost<Weight>) -> Void = { _, _ in },
            unchanged: (Edge) -> Void = { _ in },
            passCompleted: (Int) -> Void = { _ in }
        ) -> RelaxationOutcome<Weight> {
            let canRound = Self.canRound
            var needsCycleChecks = false
            var weights: [Weight] = []
            weights.reserveCapacity(arcs.count)
            // The step that last lowered the distance to each vertex. Every pass takes one step per arc.
            var changed = Array(repeating: 0, count: distances.count)

            // Reports an arc and reads its weight the first time. Returns whether to continue, because either the observer or the
            // client's cost definition can cancel the task.
            func examine(_ index: Int) -> Bool {
                guard !cancellation.hasRunOut else { return false }
                examined(arcs[index].edge)
                guard index == weights.count else { return !cancellation.hasRunOut }
                guard let value = cancellation.checkedRead(weight(arcs[index].edge)) else { return false }
                if canRound, value < .zero { needsCycleChecks = true }
                weights.append(value)
                return !cancellation.hasRunOut
            }

            // Distances only decrease. An arc has nothing better to offer if its source has kept its distance since the arc's last step.
            func improvement(along index: Int, at step: Int) -> Distance? {
                let (source, destination) = (arcs[index].source, arcs[index].destination)
                guard source >= 0, destination >= 0, changed[source] >= step - arcs.count, let start = distances[source] else { return nil }
                return self.improvement(from: start, to: destination, weight: weights[index], cancellation: cancellation)
            }

            var step = 0
            for pass in 0 ..< max(0, vertexCount - 1) {
                var improved = false
                for index in arcs.indices {
                    guard examine(index) else { return .settled }
                    let distance = improvement(along: index, at: step)
                    guard !cancellation.hasRunOut else { return .settled }
                    if let distance {
                        record(distance, at: arcs[index].destination, along: index)
                        changed[arcs[index].destination] = step
                        relaxed(arcs[index].edge, distance.cost)
                        improved = true
                    } else {
                        unchanged(arcs[index].edge)
                    }
                    step += 1
                }
                guard !cancellation.hasRunOut else { return .settled }
                passCompleted(pass)
                guard !cancellation.hasRunOut else { return .settled }
                if !improved { break }
                // Rounding can keep improving a cycle until the last pass. Look for one after
                // 8, 16, 32… passes, so that short searches need only the final check.
                if needsCycleChecks, pass >= 7, pass & (pass + 1) == 0, hasArrivalCycle(along: arcs, cancellation) { return .tangled(weights: weights) }
            }

            for index in arcs.indices {
                guard examine(index) else { return .settled }
                if improvement(along: index, at: step) != nil { return canRound ? .tangled(weights: weights) : .negativeCycle(arc: index) }
                step += 1
            }
            guard needsCycleChecks else { return .settled }
            if hasArrivalCycle(along: arcs, cancellation) { return .tangled(weights: weights) }
            guard roundedUp, !cancellation.hasRunOut else { return .settled }

            // Unlike SPFA, Bellman-Ford can receive the edges in any order.
            var outgoing: [[Int]] = Array(repeating: [], count: distances.count)
            for index in arcs.indices {
                guard !cancellation.hasRunOut else { return .settled }
                let vertex = arcs[index].source
                if vertex >= 0, distances[vertex] != nil { outgoing[vertex].append(index) }
            }
            let cycle = hiddenCycle(
                cancellation: cancellation,
                outgoing: { outgoing[$0] },
                destination: { arcs[$0].destination },
                weight: { weights[$0] }
            )
            if let cycle { return .negativeCycle(arc: cycle) }
            return .settled
        }

        /// Save both tables together. Each predecessor insertion can hash a client vertex.
        @inlinable
        func result<Vertex, Edge>(
            from source: Vertex,
            numbering: VertexNumbering<Vertex>,
            cancellation: GraphCancellation,
            hasNegativeCycle: Bool,
            edge: (Int) -> Edge
        ) -> SingleSourceShortestPaths<Vertex, Edge, Weight> {
            guard !cancellation.hasRunOut else { return .interrupted(from: source) }
            let costs = numbering.numbers.mapValues { cost(of: $0) }
            var predecessors = [Vertex: Edge?](minimumCapacity: arrivals.reduce(0) { $1 < 0 ? $0 : $0 + 1 })
            for (vertex, arc) in arrivals.enumerated() where arc >= 0 {
                guard !cancellation.hasRunOut else { return .interrupted(from: source) }
                predecessors[numbering.vertices[vertex]] = edge(arc)
            }
            guard !cancellation.hasRunOut else { return .interrupted(from: source) }
            return .init(source: source, distances: costs, predecessors: predecessors, status: hasNegativeCycle ? .negativeCycle : .complete)
        }

        @inlinable
        func hasArrivalCycle<Edge>(along arcs: [(source: Int, edge: Edge, destination: Int)], _ cancellation: GraphCancellation) -> Bool {
            Self.predecessorCycle(vertexCount: arrivals.count, cancellation: cancellation) { arrivals[$0] < 0 ? nil : arcs[arrivals[$0]].source } != nil
        }
    }

    /// How a round of relaxations ended.
    @usableFromInline
    enum RelaxationOutcome<Weight> {
        /// No edge improves a label, or the task was cancelled.
        case settled
        /// This arc improves its destination however often it is relaxed.
        case negativeCycle(arc: Int)
        /// Predecessors lead back to themselves, either around a negative cycle or because of rounding.
        case tangled(weights: [Weight])
    }
#endif
