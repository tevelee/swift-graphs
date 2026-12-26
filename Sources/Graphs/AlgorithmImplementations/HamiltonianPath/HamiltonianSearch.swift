#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    @usableFromInline
    enum HamiltonianGoal<Vertex> {
        case path
        case pathEnding(at: Vertex)
        case cycle
    }

    /// One search owns the vertex listing and the rows opened by all its attempted starts.
    @usableFromInline
    final class HamiltonianSearch<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline
        typealias Vertex = Graph.VertexDescriptor
        @usableFromInline
        typealias Edge = Graph.EdgeDescriptor
        @usableFromInline
        typealias Event = BacktrackingHamiltonianPath<Graph>.Event

        @usableFromInline let input: HamiltonianInput<Graph>
        @inlinable var cancellation: GraphCancellation { input.cancellation }
        @usableFromInline let goal: HamiltonianGoal<Vertex>
        @usableFromInline let order: HeuristicHamiltonianPath<Graph>.CandidateOrder?
        @usableFromInline let receive: ((Event) -> Void)?
        @usableFromInline var deadEnds = 0
        /// Present once the search has met enough dead ends to pay for it.
        @usableFromInline var remaining: RemainingVertices<Vertex>?

        @inlinable
        init(
            input: HamiltonianInput<Graph>,
            goal: HamiltonianGoal<Vertex>,
            order: HeuristicHamiltonianPath<Graph>.CandidateOrder?,
            receive: ((Event) -> Void)?
        ) {
            self.input = input
            self.goal = goal
            self.order = order
            self.receive = receive
        }

        @inlinable
        func run(from source: Vertex?) -> GraphPath<Vertex, Edge>? {
            let listing = input.listing
            let vertices = input.vertices
            guard !cancellation.hasRunOut, !listing.isEmpty else { return nil }
            if case .pathEnding(let target) = goal, !vertices.contains(target) { return nil }
            if let source {
                guard vertices.contains(source) else { return nil }
                return attempt(from: source)
            }
            // Only heuristic paths rank starts by degree. Cycles use listing order.
            let starts: [Vertex]
            if case .path = goal, order != nil {
                starts = cancellation.sorted(listing, by: lowerDegree)
            } else {
                starts = listing
            }
            for start in starts {
                guard !cancellation.hasRunOut else { return nil }
                receive?(.vertexExamined(start))
                guard !cancellation.hasRunOut else { return nil }
                if let path = attempt(from: start) { return path }
                // A cycle passes through every vertex, so another start finds none either.
                if case .cycle = goal, remaining != nil { return nil }
            }
            return nil
        }

        @inlinable
        func lowerDegree(_ a: Vertex, _ b: Vertex) -> Bool {
            input.row(a).neighbors.count < input.row(b).neighbors.count
        }

        @inlinable
        func choices(_ vertex: Vertex, visited: Set<Vertex>) -> [Vertex] {
            let neighbors = input.destinations(from: vertex)
            guard let order, !cancellation.hasRunOut else { return neighbors }
            let candidates = neighbors.filter { !visited.contains($0) }
            switch order {
                case .custom(let precedes):
                    return cancellation.sorted(candidates) { precedes(vertex, $0, $1) }
                case .heuristic(.random):
                    // Shuffle incidences before dropping repeats so parallel edges
                    // retain their weight in the random choice of a first successor.
                    let incidences = input.row(vertex).neighbors
                    if incidences.count == neighbors.count { return candidates.shuffled() }
                    var seen: Set<Vertex> = []
                    return incidences.shuffled().filter { !visited.contains($0) && seen.insert($0).inserted }
                case .heuristic(.degreeBased), .heuristic(.nearestNeighbor):
                    return cancellation.sorted(candidates, by: lowerDegree)
            }
        }

        @inlinable
        func canExtend(from vertex: Vertex) -> Bool {
            // Reaching the required end early leaves no way to visit it last.
            if case .pathEnding(let target) = goal { return vertex != target }
            return true
        }

        /// Keep a cursor at each depth so a long path never consumes the call stack.
        @inlinable
        func attempt(from source: Vertex) -> GraphPath<Vertex, Edge>? {
            var path = [source]
            var visited: Set = [source]
            var edges: [Edge] = []
            var cursors: [IndexingIterator<[Vertex]>] = []
            remaining?.visit(source)
            receive?(.vertexAddedToPath(source))

            while let current = path.last {
                guard !cancellation.hasRunOut else { return nil }
                // A new vertex has no cursor yet. Either finish, abandon this prefix or open its row.
                if cursors.count < path.count {
                    if visited.count == input.vertices.count {
                        switch goal {
                            case .cycle:
                                if let closing = input.edges(from: current, to: source).first, !cancellation.hasRunOut {
                                    edges.append(closing)
                                    path.append(source)
                                    receive?(.vertexAddedToPath(source))
                                    guard !cancellation.hasRunOut else { return nil }
                                    return GraphPath(source: source, destination: source, vertices: path, edges: edges)
                                }
                            case .pathEnding(let target) where current != target: break
                            default: return GraphPath(source: source, destination: current, vertices: path, edges: edges)
                        }
                    } else if canExtend(from: current), remaining?.areOutOfReach != true {
                        cursors.append(choices(current, visited: visited).makeIterator())
                    }
                }
                guard !cancellation.hasRunOut else { return nil }
                if cursors.count == path.count, let neighbor = cursors[cursors.count - 1].next() {
                    receive?(.vertexExamined(neighbor))
                    guard !cancellation.hasRunOut else { return nil }
                    let parallel = input.edges(from: current, to: neighbor)
                    guard !cancellation.hasRunOut, let first = parallel.first else { return nil }
                    if let receive {
                        cancellation.forEach(parallel) { receive(.edgeExamined($0)) }
                    }
                    guard !cancellation.hasRunOut else { return nil }
                    guard visited.insert(neighbor).inserted else { continue }
                    edges.append(first)
                    path.append(neighbor)
                    remaining?.visit(neighbor)
                    receive?(.vertexAddedToPath(neighbor))
                } else {
                    if cursors.count == path.count { cursors.removeLast() }
                    // The start has no edge. Removing it ends this attempt.
                    path.removeLast()
                    _ = edges.popLast()
                    visited.remove(current)
                    remaining?.removeLast()
                    receive?(.vertexRemovedFromPath(current))
                    guard !cancellation.hasRunOut else { return nil }
                    receive?(.vertexBacktracked(current))
                    guard !cancellation.hasRunOut else { return nil }
                    trackRemainingVertices(after: path)
                }
            }
            return nil
        }

        /// Most searches meet few dead ends, so counting the ways between the remaining vertices starts late.
        @inlinable
        func trackRemainingVertices(after path: [Vertex]) {
            guard remaining == nil else { return }
            deadEnds += 1
            guard deadEnds > 2 * input.vertices.count else { return }
            var tracked = RemainingVertices(input.listing, goal: goal, cancellation: cancellation, destinations: input.destinations(from:))
            for vertex in path { tracked.visit(vertex) }
            remaining = tracked
        }
    }
#endif
