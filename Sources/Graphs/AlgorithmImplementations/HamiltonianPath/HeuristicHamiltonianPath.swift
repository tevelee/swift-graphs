#if GRAPHS_USES_TRAITS && !GRAPHS_TOURS
    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
#endif
extension HeuristicHamiltonianPath {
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
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// A start or a neighbor of the last vertex on the path is about to be tried.
        case vertexExamined(Graph.VertexDescriptor)
        /// An edge leads from the last vertex on the path to the neighbor being tried. Parallel edges are sent one by one.
        case edgeExamined(Graph.EdgeDescriptor)
        /// A vertex joined the end of the path. A cycle adds its start again to close.
        case vertexAddedToPath(Graph.VertexDescriptor)
        /// A vertex left the end of the path, because the path could not be completed through it.
        case vertexRemovedFromPath(Graph.VertexDescriptor)
        /// The search returns to the vertex before this one. Sent right after the vertex left the path.
        case vertexBacktracked(Graph.VertexDescriptor)
    }

    /// Selectors for heuristic Hamiltonian events.
    public enum EventCases {
        /// Selects vertices as they are tried.
        public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
            .vertexExamined
        }
        /// Selects edges to the neighbors being tried.
        public static var edgeExamined: AlgorithmEventCase<Event, Graph.EdgeDescriptor> {
            .edgeExamined
        }
        /// Selects vertices as they join the path.
        public static var vertexAddedToPath: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
            .init {
                guard case .vertexAddedToPath(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects vertices as they leave the path.
        public static var vertexRemovedFromPath: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
            .init {
                guard case .vertexRemovedFromPath(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects vertices that the search returns from.
        public static var vertexBacktracked: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
            .init {
                guard case .vertexBacktracked(let value) = $0 else { return nil }
                return value
            }
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
    extension BacktrackingHamiltonianPath {
        /// Orders the unvisited successors tried at each step. The search still backtracks.
        @inlinable
        public func orderingCandidates(by heuristic: HeuristicHamiltonianPath<Graph>.Heuristic) -> HeuristicHamiltonianPath<Graph> {
            .init(heuristic: heuristic)
        }

        /// Tries unvisited successors in the supplied order, preserving ties in edge order.
        @inlinable
        public func orderingCandidates(by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> HeuristicHamiltonianPath<Graph> {
            .init(order: { _, lhs, rhs in precedes(lhs, rhs) })
        }

        /// Compares two unvisited successors relative to the vertex being expanded.
        @inlinable
        public func orderingCandidates(
            by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool
        ) -> HeuristicHamiltonianPath<Graph> {
            .init(order: precedes)
        }
    }

    /// Heuristic algorithm for finding Hamiltonian paths and cycles.
    ///
    /// This algorithm uses various heuristics to guide the search for Hamiltonian
    /// paths and cycles, potentially finding solutions faster than pure backtracking.
    ///
    /// - Complexity: O(V!) in the worst case where V is the number of vertices
    public struct HeuristicHamiltonianPath<Graph: IncidenceGraph & VertexListGraph>
    where Graph.VertexDescriptor: Hashable {

        @usableFromInline enum CandidateOrder {
            case heuristic(Heuristic)
            case custom((Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool)
        }

        @usableFromInline let order: CandidateOrder

        @inlinable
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
        public func hamiltonianPath(
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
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
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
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
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            search(for: .pathEnding(at: destination), from: source, in: HamiltonianInput(graph), observation: observation)
        }

        /// Finds a Hamiltonian cycle in the graph.
        ///
        /// - Parameters:
        ///   - graph: The graph to search in
        ///   - observation: An optional observation to observe the algorithm progress
        /// - Returns: A Hamiltonian cycle if one exists, nil otherwise
        @inlinable
        public func hamiltonianCycle(
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            search(for: .cycle, from: nil, in: HamiltonianInput(graph), observation: observation)
        }

        @inlinable
        func search(
            for goal: HamiltonianGoal<Graph.VertexDescriptor>,
            from source: Graph.VertexDescriptor?,
            in input: HamiltonianInput<Graph>,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            HamiltonianSearch(
                input: input,
                goal: goal,
                order: order,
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
            ).run(from: source)
        }
    }

    extension HeuristicHamiltonianPath.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

    extension HeuristicHamiltonianPath: AlgorithmObserving {}
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_TOURS
    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
#endif
extension HeuristicHamiltonianPath.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
