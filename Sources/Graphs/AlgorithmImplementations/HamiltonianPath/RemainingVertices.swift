#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// Counts the ways into and out of the vertices that a Hamiltonian search still has to visit.
    ///
    /// The path can only continue through its last vertex and the vertices it has not visited. If one of those has no way in,
    /// or too many have no way out, no continuation of the path visits them all.
    @usableFromInline
    struct RemainingVertices<Vertex: Hashable> {
        /// The position of each vertex in the arrays below. Loops and parallel edges do not add a way.
        @usableFromInline let positions: [Vertex: Int]
        @usableFromInline var successors: [[Int]]
        @usableFromInline var predecessors: [[Int]]

        /// Whether the path has to reach the vertex. The start of a cycle remains, because the cycle returns to it.
        @usableFromInline var remains: [Bool]
        /// The predecessors that remain or are the last vertex of the path.
        @usableFromInline var waysIn: [Int]
        /// The successors that remain.
        @usableFromInline var waysOut: [Int]
        @usableFromInline var path: [Int] = []

        /// The vertex where the path has to end, if there is only one.
        @usableFromInline var end: Int?
        @usableFromInline let isCycle: Bool
        /// The number of remaining vertices without a way in.
        @usableFromInline var withoutWayIn = 0
        /// The number of remaining vertices without a way out, except for the required end.
        @usableFromInline var withoutWayOut = 0

        @inlinable
        init(_ listing: [Vertex], goal: HamiltonianGoal<Vertex>, cancellation: GraphCancellation, destinations: (Vertex) -> [Vertex]) {
            // A graph can list a vertex twice.
            var positions: [Vertex: Int] = [:]
            let vertices = listing.filter { positions.updateValue(positions[$0] ?? positions.count, forKey: $0) == nil }
            self.positions = positions
            successors = Array(repeating: [], count: vertices.count)
            predecessors = successors
            remains = Array(repeating: true, count: vertices.count)
            switch goal {
                case .path: (end, isCycle) = (nil, false)
                case .pathEnding(let target): (end, isCycle) = (positions[target], false)
                case .cycle: (end, isCycle) = (nil, true)
            }
            for (position, vertex) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { break }
                successors[position] = destinations(vertex).compactMap { positions[$0] }.filter { $0 != position }
                for next in successors[position] { predecessors[next].append(position) }
            }
            waysIn = predecessors.map(\.count)
            waysOut = successors.map(\.count)
            for position in vertices.indices {
                if waysIn[position] == 0 { withoutWayIn += 1 }
                if waysOut[position] == 0 && position != end { withoutWayOut += 1 }
            }
        }

        /// Whether no continuation of the path can visit every remaining vertex.
        @inlinable
        var areOutOfReach: Bool {
            // A path can end at one vertex without a way out, unless its end is given.
            guard withoutWayIn == 0, withoutWayOut <= (end == nil ? 1 : 0), let last = path.last else { return true }
            // Two vertices cannot both come next.
            return successors[last].lazy.filter { remains[$0] && waysIn[$0] == 1 }.prefix(2).count == 2
        }

        /// Adds a vertex to the end of the path.
        @inlinable
        mutating func visit(_ vertex: Vertex) {
            guard let next = positions[vertex] else { return }
            if isCycle && path.isEmpty {
                end = next
                if waysOut[next] == 0 { withoutWayOut -= 1 }
            } else {
                remains[next] = false
                if waysIn[next] == 0 { withoutWayIn -= 1 }
                if waysOut[next] == 0 && next != end { withoutWayOut -= 1 }
                for previous in predecessors[next] {
                    waysOut[previous] -= 1
                    if waysOut[previous] == 0 && remains[previous] && previous != end { withoutWayOut += 1 }
                }
            }
            if let last = path.last {
                for other in successors[last] {
                    waysIn[other] -= 1
                    if waysIn[other] == 0 && remains[other] { withoutWayIn += 1 }
                }
            }
            path.append(next)
        }

        /// Removes the last vertex from the path. Each step undoes one of ``visit(_:)``, in reverse order.
        @inlinable
        mutating func removeLast() {
            guard let removed = path.popLast() else { return }
            if let last = path.last {
                for other in successors[last] {
                    if waysIn[other] == 0 && remains[other] { withoutWayIn -= 1 }
                    waysIn[other] += 1
                }
            }
            if isCycle && path.isEmpty {
                if waysOut[removed] == 0 { withoutWayOut += 1 }
                end = nil
            } else {
                for previous in predecessors[removed] {
                    if waysOut[previous] == 0 && remains[previous] && previous != end { withoutWayOut -= 1 }
                    waysOut[previous] += 1
                }
                if waysOut[removed] == 0 && removed != end { withoutWayOut += 1 }
                if waysIn[removed] == 0 { withoutWayIn += 1 }
                remains[removed] = true
            }
        }
    }
#endif
