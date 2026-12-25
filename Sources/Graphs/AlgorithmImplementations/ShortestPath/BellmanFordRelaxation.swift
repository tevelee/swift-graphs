#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    // Keep out-of-range labels available for cycle checks and later steps of
    // opposite sign. Only representable distances belong in the public map.
    @usableFromInline
    struct RelaxationLabels<Vertex: Hashable, Weight: AdditiveArithmetic & Comparable> {
        @usableFromInline var costs: [Vertex: Cost<Weight>] = [:]
        @usableFromInline var outOfRange = SparsePropertyMap<Vertex, RelaxationDistance<Weight>>()

        @inlinable init() {}

        @inlinable
        func distance(to vertex: Vertex) -> RelaxationDistance<Weight>? {
            if case .finite(let cost) = costs[vertex] { return RelaxationDistance(cost) }
            return outOfRange[vertex]
        }

        @inlinable
        func improvement(from source: Vertex, to destination: Vertex, weight: Weight) -> RelaxationDistance<Weight>? {
            guard let start = distance(to: source) else { return nil }
            return improvement(startingAt: start, to: destination, weight: weight)
        }

        @inlinable
        func improvement(startingAt start: RelaxationDistance<Weight>, to destination: Vertex, weight: Weight) -> RelaxationDistance<Weight>? {
            guard let cost = costs[destination] else { return nil }
            let candidate = start + RelaxationDistance(weight)
            switch cost {
                case .finite(let value):
                    if RelaxationDistance(value) <= candidate { return nil }
                case .infinite:
                    if let previous = outOfRange[destination], previous <= candidate { return nil }
            }
            return candidate
        }

        @inlinable
        mutating func record(_ distance: RelaxationDistance<Weight>, at vertex: Vertex) {
            costs[vertex] = distance.cost
            if distance.wraps != 0 {
                outOfRange[vertex] = distance
            } else if !outOfRange.values.isEmpty {
                outOfRange[vertex] = nil
            }
        }

        /// Relaxes the given starting distances. An edge that still improves its
        /// destination after V − 1 passes witnesses a reachable negative cycle.
        /// If sums can round, that edge or a cycle of predecessors only suggests one.
        @inlinable
        mutating func relax<Arc>(
            cancellation: GraphCancellation,
            vertexCount: Int,
            along edges: [(source: Vertex, edge: Arc, destination: Vertex)],
            weight: (Arc) -> Weight,
            examined: (Arc) -> Void = { _ in },
            relaxed: (Arc, Vertex, Cost<Weight>) -> Void = { _, _, _ in },
            unchanged: (Arc) -> Void = { _ in },
            passCompleted: (Int) -> Void = { _ in },
            hasPredecessorCycle: () -> Bool
        ) -> RelaxationOutcome<Arc> {
            // Either the observer or the client's cost definition can cancel the task.
            func checkedWeight(_ edge: Arc) -> Weight? {
                guard !cancellation.hasRunOut else { return nil }
                examined(edge)
                guard !cancellation.hasRunOut else { return nil }
                let value = weight(edge)
                return cancellation.hasRunOut ? nil : value
            }

            let canRound = Self.canRound
            var needsCycleChecks = false
            for pass in 0 ..< max(0, vertexCount - 1) {
                var improved = false
                for (source, edge, end) in edges {
                    guard let value = checkedWeight(edge) else { return .settled }
                    if canRound, pass == 0, value < .zero { needsCycleChecks = true }
                    if let cost = improvement(from: source, to: end, weight: value) {
                        record(cost, at: end)
                        relaxed(edge, end, cost.cost)
                        improved = true
                    } else {
                        unchanged(edge)
                    }
                }
                guard !cancellation.hasRunOut else { return .settled }
                passCompleted(pass)
                if !improved { break }
                // Rounding can keep improving a cycle until the last pass. Look for one after
                // 8, 16, 32… passes, so that short searches need only the final check.
                if needsCycleChecks, pass >= 7, pass & (pass + 1) == 0, hasPredecessorCycle() { return .tangled }
            }

            for (source, edge, end) in edges {
                guard let value = checkedWeight(edge) else { return .settled }
                if improvement(from: source, to: end, weight: value) != nil { return canRound ? .tangled : .negativeCycle(edge) }
            }
            return needsCycleChecks && hasPredecessorCycle() ? .tangled : .settled
        }
    }

    /// How a round of relaxations ended.
    @usableFromInline
    enum RelaxationOutcome<Arc> {
        /// No edge improves a label, or the task was cancelled.
        case settled
        /// This edge improves its destination however often it is relaxed.
        case negativeCycle(Arc)
        /// Predecessors lead back to themselves, either around a negative cycle or because of rounding.
        case tangled
    }
#endif
