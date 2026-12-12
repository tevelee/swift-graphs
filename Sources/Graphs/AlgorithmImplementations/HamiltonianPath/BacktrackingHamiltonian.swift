#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// Backtracking algorithm for finding Hamiltonian paths and cycles.
    ///
    /// This algorithm uses backtracking to systematically explore all possible
    /// paths and cycles in the graph to find Hamiltonian ones.
    ///
    /// - Complexity: O(V!) in the worst case where V is the number of vertices
    public struct BacktrackingHamiltonian<Graph: IncidenceGraph & VertexListGraph>
    where Graph.VertexDescriptor: Hashable {

        /// An event emitted while the backtracking Hamiltonian algorithm runs.
        public enum Event {
            case vertexExamined(Graph.VertexDescriptor)
            case edgeExamined(Graph.EdgeDescriptor)
            case vertexAddedToPath(Graph.VertexDescriptor)
            case vertexRemovedFromPath(Graph.VertexDescriptor)
            case vertexBacktracked(Graph.VertexDescriptor)
        }

        /// Selectors for backtracking Hamiltonian events.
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

        /// Creates a new backtracking Hamiltonian algorithm.
        @inlinable
        public init() {}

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

            // Try starting from each vertex
            for startVertex in vertices {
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
                choices: { vertex, _ in Array(graph.successors(of: vertex)) },
                receive: observation.map { observation in { observation.receive($0) } }
            )
        }
    }

    extension BacktrackingHamiltonian: AlgorithmObserving {}
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension BacktrackingHamiltonian.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
