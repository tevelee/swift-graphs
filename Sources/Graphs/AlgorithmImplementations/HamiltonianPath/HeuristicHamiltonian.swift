#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension BacktrackingHamiltonian {
        /// Orders the unvisited successors tried at each step. The search still backtracks.
        public func orderingCandidates(by heuristic: HeuristicHamiltonian<Graph>.Heuristic) -> HeuristicHamiltonian<Graph> {
            .init(heuristic: heuristic)
        }

        /// Tries unvisited successors in the supplied order, preserving ties in edge order.
        public func orderingCandidates(by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> HeuristicHamiltonian<Graph> {
            .init(order: { _, lhs, rhs in precedes(lhs, rhs) })
        }

        /// Compares two unvisited successors relative to the vertex being expanded.
        public func orderingCandidates(
            by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool
        ) -> HeuristicHamiltonian<Graph> {
            .init(order: precedes)
        }
    }

    /// Heuristic algorithm for finding Hamiltonian paths and cycles.
    ///
    /// This algorithm uses various heuristics to guide the search for Hamiltonian
    /// paths and cycles, potentially finding solutions faster than pure backtracking.
    ///
    /// - Complexity: O(V!) in the worst case where V is the number of vertices
    public struct HeuristicHamiltonian<Graph: IncidenceGraph & VertexListGraph>
    where Graph.VertexDescriptor: Hashable {

        /// The heuristic strategy to use.
        public enum Heuristic {
            /// Prioritize vertices with lower degree.
            case degreeBased
            /// Use random selection.
            case random
            /// Use nearest neighbor approach.
            case nearestNeighbor
        }

        /// An event emitted while the heuristic Hamiltonian algorithm runs.
        public enum Event {
            case vertexExamined(Graph.VertexDescriptor)
            case edgeExamined(Graph.EdgeDescriptor)
            case vertexAddedToPath(Graph.VertexDescriptor)
            case vertexRemovedFromPath(Graph.VertexDescriptor)
            case vertexBacktracked(Graph.VertexDescriptor)
        }

        /// Selectors for heuristic Hamiltonian events.
        public enum EventCases {
            public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var edgeExamined: AlgorithmEventCase<Event, Graph.EdgeDescriptor> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var vertexAddedToPath: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .vertexAddedToPath(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var vertexRemovedFromPath: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .vertexRemovedFromPath(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var vertexBacktracked: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .vertexBacktracked(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        @usableFromInline enum CandidateOrder {
            case heuristic(Heuristic)
            case custom((Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool)
        }

        @usableFromInline let order: CandidateOrder

        init(order: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) {
            self.order = .custom(order)
        }

        /// Creates a new heuristic Hamiltonian algorithm.
        ///
        /// - Parameter heuristic: The heuristic strategy to use (default: .degreeBased)
        @inlinable
        public init(heuristic: Heuristic = .degreeBased) {
            self.order = .heuristic(heuristic)
        }

        /// Finds a Hamiltonian path in the graph.
        ///
        /// - Parameters:
        ///   - graph: The graph to search in
        ///   - observation: An optional observation to observe the algorithm progress
        /// - Returns: A Hamiltonian path if one exists, nil otherwise
        @inlinable
        public func hamiltonianPath(in graph: Graph, observation: AlgorithmObservation<Event>? = nil) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            let vertices = Array(graph.vertices())
            guard !vertices.isEmpty else { return nil }

            // Try starting from each vertex, prioritizing those with lower degree
            let sortedVertices = vertices.sorted {
                graph.outDegree(of: $0) < graph.outDegree(of: $1)
            }

            for startVertex in sortedVertices {
                observation?.receive(.vertexExamined(startVertex))
                if let path = findHamiltonianPath(from: startVertex, in: graph, observation: observation) {
                    return path
                }
            }

            return nil
        }

        /// Finds a Hamiltonian path starting from a specific vertex.
        ///
        /// - Parameters:
        ///   - source: The starting vertex
        ///   - graph: The graph to search in
        ///   - observation: An optional observation to observe the algorithm progress
        /// - Returns: A Hamiltonian path if one exists, nil otherwise
        @inlinable
        public func hamiltonianPath(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            return findHamiltonianPath(from: source, in: graph, observation: observation)
        }

        /// Finds a Hamiltonian path between two specific vertices.
        ///
        /// - Parameters:
        ///   - source: The starting vertex
        ///   - destination: The ending vertex
        ///   - graph: The graph to search in
        ///   - observation: An optional observation to observe the algorithm progress
        /// - Returns: A Hamiltonian path if one exists, nil otherwise
        @inlinable
        public func hamiltonianPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            return findHamiltonianPath(from: source, to: destination, in: graph, observation: observation)
        }

        /// Finds a Hamiltonian cycle in the graph.
        ///
        /// - Parameters:
        ///   - graph: The graph to search in
        ///   - observation: An optional observation to observe the algorithm progress
        /// - Returns: A Hamiltonian cycle if one exists, nil otherwise
        @inlinable
        public func hamiltonianCycle(in graph: Graph, observation: AlgorithmObservation<Event>? = nil) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            let vertices = Array(graph.vertices())
            guard !vertices.isEmpty else { return nil }

            // Try starting from each vertex
            for startVertex in vertices {
                observation?.receive(.vertexExamined(startVertex))
                if let cycle = findHamiltonianCycle(from: startVertex, in: graph, observation: observation) {
                    return cycle
                }
            }

            return nil
        }

        @usableFromInline
        func findHamiltonianPath(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            search(for: .path, in: graph, observation: observation).run(from: source)
        }

        @usableFromInline
        func findHamiltonianPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            search(for: .pathEnding(at: destination), in: graph, observation: observation).run(from: source)
        }

        @usableFromInline
        func findHamiltonianCycle(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            search(for: .cycle, in: graph, observation: observation).run(from: source)
        }

        private func search(
            for goal: HamiltonianSearch<Graph>.Goal,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> HamiltonianSearch<Graph> {
            HamiltonianSearch(
                graph: graph,
                goal: goal,
                choices: { vertex, visited in
                    applyHeuristic(from: vertex, to: graph.successors(of: vertex).filter { !visited.contains($0) }, in: graph)
                },
                receive: observation.map { observation in
                    { event in
                        switch event {
                            case .vertexExamined(let vertex): observation.receive(.vertexExamined(vertex))
                            case .edgeExamined(let edge): observation.receive(.edgeExamined(edge))
                            case .vertexAddedToPath(let vertex): observation.receive(.vertexAddedToPath(vertex))
                            case .vertexRemovedFromPath(let vertex): observation.receive(.vertexRemovedFromPath(vertex))
                            case .vertexBacktracked(let vertex): observation.receive(.vertexBacktracked(vertex))
                        }
                    }
                }
            )
        }

        private func applyHeuristic(
            from current: Graph.VertexDescriptor,
            to neighbors: [Graph.VertexDescriptor],
            in graph: Graph
        ) -> [Graph.VertexDescriptor] {
            switch order {
                case .custom(let precedes):
                    return neighbors.sorted { precedes(current, $0, $1) }
                case .heuristic(.random):
                    return neighbors.shuffled()
                case .heuristic(.degreeBased), .heuristic(.nearestNeighbor):
                    // Both existing heuristics use out-degree to rank successors.
                    return neighbors.sorted { graph.outDegree(of: $0) < graph.outDegree(of: $1) }
            }
        }
    }

    extension HeuristicHamiltonian: AlgorithmObserving {}
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension HeuristicHamiltonian.Event: VertexExaminedEvent, EdgeExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }
    }
#endif
