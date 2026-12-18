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
            search(for: .path, from: nil, in: HamiltonianInput(graph), observation: observation)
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
            search(for: .path, from: source, in: HamiltonianInput(graph), observation: observation)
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
            search(for: .pathEnding(at: destination), from: source, in: HamiltonianInput(graph), observation: observation)
        }

        /// Finds a Hamiltonian cycle in the graph.
        ///
        /// - Parameters:
        ///   - graph: The graph to search in
        ///   - observation: An optional observation to observe the algorithm progress
        /// - Returns: A Hamiltonian cycle if one exists, nil otherwise
        @inlinable
        public func hamiltonianCycle(in graph: Graph, observation: AlgorithmObservation<Event>? = nil) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            search(for: .cycle, from: nil, in: HamiltonianInput(graph), observation: observation)
        }

        @usableFromInline
        func search(
            for goal: HamiltonianGoal<Graph.VertexDescriptor>,
            from source: Graph.VertexDescriptor?,
            in input: HamiltonianInput<Graph>,
            observation: AlgorithmObservation<Event>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            HamiltonianSearch(
                input: input,
                goal: goal,
                order: nil,
                receive: observation.map { observation in { observation.receive($0) } }
            ).run(from: source)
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
