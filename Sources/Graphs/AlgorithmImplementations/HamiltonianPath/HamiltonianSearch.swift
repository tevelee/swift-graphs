#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// The search behind the backtracking and the heuristic Hamiltonian algorithms.
    ///
    /// The path grows one vertex at a time and gives up its last vertex at every dead end. The neighbors left to try
    /// are kept in an array, so a long path does not overflow the call stack.
    struct HamiltonianSearch<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        typealias Vertex = Graph.VertexDescriptor
        typealias Event = BacktrackingHamiltonian<Graph>.Event

        /// What the path has to become. It visits every vertex once in each case.
        enum Goal {
            case path
            case pathEnding(at: Vertex)
            case cycle
        }

        let graph: Graph
        let goal: Goal
        /// The neighbors to continue to from a vertex, in order. The search skips the ones on the path.
        let choices: (Vertex, _ visited: Set<Vertex>) -> [Vertex]
        let receive: ((Event) -> Void)?

        /// Finds the first result that starts at `source`. A cycle ends with `source` again.
        func run(from source: Vertex) -> Path<Vertex, Graph.EdgeDescriptor>? {
            let vertexCount = Array(graph.vertices()).count
            var path = [source]
            var visited: Set = [source]
            receive?(.vertexAddedToPath(source))

            /// Whether the path is a result, or `nil` while it has to grow.
            func outcome(at vertex: Vertex) -> Bool? {
                let isComplete = visited.count == vertexCount
                switch goal {
                    case .path: return isComplete ? true : nil
                    case .pathEnding(let target): return vertex == target ? isComplete : nil
                    case .cycle: return isComplete ? graph.successors(of: vertex).contains(source) : nil
                }
            }

            func removeLast() {
                let vertex = path.removeLast()
                visited.remove(vertex)
                receive?(.vertexRemovedFromPath(vertex))
                receive?(.vertexBacktracked(vertex))
            }

            var isFound = outcome(at: source)
            var remaining = [choices(source, visited).makeIterator()]
            while isFound == nil, let current = path.last {
                guard let neighbor = remaining[remaining.count - 1].next() else {
                    remaining.removeLast()
                    if remaining.isEmpty { return nil }
                    removeLast()
                    continue
                }
                receive?(.vertexExamined(neighbor))
                if let receive {
                    for edge in graph.outgoingEdges(of: current) where graph.destination(of: edge) == neighbor {
                        receive(.edgeExamined(edge))
                    }
                }
                guard visited.insert(neighbor).inserted else { continue }
                path.append(neighbor)
                receive?(.vertexAddedToPath(neighbor))

                isFound = outcome(at: neighbor)
                if isFound == nil {
                    remaining.append(choices(neighbor, visited).makeIterator())
                } else if isFound == false {
                    removeLast()
                    isFound = nil
                }
            }
            guard isFound == true else { return nil }
            if case .cycle = goal {
                path.append(source)
                receive?(.vertexAddedToPath(source))
            }
            return edges(along: path).map { Path(source: source, destination: path[path.count - 1], vertices: path, edges: $0) }
        }

        private func edges(along path: [Vertex]) -> [Graph.EdgeDescriptor]? {
            var edges: [Graph.EdgeDescriptor] = []
            for (source, destination) in zip(path, path.dropFirst()) {
                guard let edge = graph.outgoingEdges(of: source).first(where: { graph.destination(of: $0) == destination }) else { return nil }
                edges.append(edge)
            }
            return edges
        }
    }
#endif
