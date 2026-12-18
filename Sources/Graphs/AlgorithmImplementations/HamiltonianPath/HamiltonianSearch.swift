#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    @usableFromInline
    enum HamiltonianGoal<Vertex> {
        case path
        case pathEnding(at: Vertex)
        case cycle
    }

    /// One search owns the vertex listing and the rows opened by all its attempted starts.
    final class HamiltonianSearch<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        typealias Vertex = Graph.VertexDescriptor
        typealias Edge = Graph.EdgeDescriptor
        typealias Event = BacktrackingHamiltonian<Graph>.Event

        private struct Row {
            // Keep incidence order (including repeats) and the original parallel edges for observations.
            var neighbors: [Vertex] = []
            var edges: [Vertex: [Edge]] = [:]
        }

        private let graph: Graph
        private let goal: HamiltonianGoal<Vertex>
        private let order: HeuristicHamiltonian<Graph>.CandidateOrder?
        private let receive: ((Event) -> Void)?
        private let cancellation = GraphCancellation(Graph.self)
        private let listing: [Vertex]
        private let vertices: Set<Vertex>
        private var rows: [Vertex: Row] = [:]

        init(
            graph: Graph,
            goal: HamiltonianGoal<Vertex>,
            order: HeuristicHamiltonian<Graph>.CandidateOrder?,
            receive: ((Event) -> Void)?
        ) {
            self.graph = graph
            self.goal = goal
            self.order = order
            self.receive = receive
            listing = cancellation.collected(graph.vertices())
            vertices = Set(listing)
        }

        func run(from source: Vertex?) -> Path<Vertex, Edge>? {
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
            }
            return nil
        }

        private func row(_ vertex: Vertex) -> Row {
            if let row = rows[vertex] { return row }
            var row = Row()
            graph.forEachDestination(from: vertex, cancellation: cancellation) { edge, next in
                guard vertices.contains(next) else { return }
                row.neighbors.append(next)
                row.edges[next, default: []].append(edge)
            }
            if !cancellation.hasRunOut { rows[vertex] = row }
            return row
        }

        private func lowerDegree(_ a: Vertex, _ b: Vertex) -> Bool {
            row(a).neighbors.count < row(b).neighbors.count
        }

        private func choices(_ vertex: Vertex, visited: Set<Vertex>) -> [Vertex] {
            let neighbors = row(vertex).neighbors
            guard let order, !cancellation.hasRunOut else { return neighbors }
            let candidates = neighbors.filter { !visited.contains($0) }
            switch order {
                case .custom(let precedes):
                    return cancellation.sorted(candidates) { precedes(vertex, $0, $1) }
                case .heuristic(.random):
                    return candidates.shuffled()
                case .heuristic(.degreeBased), .heuristic(.nearestNeighbor):
                    return cancellation.sorted(candidates, by: lowerDegree)
            }
        }

        private func canExtend(from vertex: Vertex) -> Bool {
            // Reaching the required end early leaves no way to visit it last.
            if case .pathEnding(let target) = goal { return vertex != target }
            return true
        }

        /// Keep a cursor at each depth so a long path never consumes the call stack.
        private func attempt(from source: Vertex) -> Path<Vertex, Edge>? {
            var path = [source]
            var visited: Set = [source]
            var edges: [Edge] = []
            var remaining: [IndexingIterator<[Vertex]>] = []
            receive?(.vertexAddedToPath(source))

            while let current = path.last {
                guard !cancellation.hasRunOut else { return nil }
                // A new vertex has no cursor yet. Either finish, abandon this prefix or open its row.
                if remaining.count < path.count {
                    if visited.count == vertices.count {
                        switch goal {
                            case .cycle:
                                if let closing = row(current).edges[source]?.first, !cancellation.hasRunOut {
                                    edges.append(closing)
                                    path.append(source)
                                    receive?(.vertexAddedToPath(source))
                                    guard !cancellation.hasRunOut else { return nil }
                                    return Path(source: source, destination: source, vertices: path, edges: edges)
                                }
                            case .pathEnding(let target) where current != target: break
                            default: return Path(source: source, destination: current, vertices: path, edges: edges)
                        }
                    } else if canExtend(from: current) {
                        remaining.append(choices(current, visited: visited).makeIterator())
                    }
                }
                guard !cancellation.hasRunOut else { return nil }
                if remaining.count == path.count, let neighbor = remaining[remaining.count - 1].next() {
                    receive?(.vertexExamined(neighbor))
                    guard !cancellation.hasRunOut, let parallel = rows[current]?.edges[neighbor], let first = parallel.first else { return nil }
                    if let receive {
                        cancellation.forEach(parallel) { receive(.edgeExamined($0)) }
                    }
                    guard !cancellation.hasRunOut else { return nil }
                    guard visited.insert(neighbor).inserted else { continue }
                    edges.append(first)
                    path.append(neighbor)
                    receive?(.vertexAddedToPath(neighbor))
                } else {
                    if remaining.count == path.count { remaining.removeLast() }
                    guard path.count > 1 else { return nil }
                    path.removeLast()
                    edges.removeLast()
                    visited.remove(current)
                    receive?(.vertexRemovedFromPath(current))
                    guard !cancellation.hasRunOut else { return nil }
                    receive?(.vertexBacktracked(current))
                }
            }
            return nil
        }
    }
#endif
