#if GRAPHS_USES_TRAITS && !GRAPHS_ISOMORPHISM
    @available(*, unavailable, message: "Enable the \"Isomorphism\" trait of swift-graphs in Package.swift.")
#endif
extension VF2 {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// A vertex of the first graph and its possible partner in the second.
    public struct VertexPair {
        /// The vertex of the first graph.
        public let first: Vertex
        /// The vertex of the second graph.
        public let second: Vertex

        @inlinable
        init(first: Vertex, second: Vertex) {
            self.first = first
            self.second = second
        }
    }

    /// An event emitted while the VF2 search runs.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// A vertex of the first graph is about to look for its partner.
        case vertexExamined(Vertex)
        /// Two vertices are about to be compared as a possible pair.
        case mappingTried(VertexPair)
        /// Every vertex has a partner. The keys are vertices of the first graph.
        case mappingFound([Vertex: Vertex])
        /// An accepted pair was given up, because the remaining vertices could not be paired.
        case mappingBacktracked(VertexPair)
    }

    /// Selects one kind of event, as in `.observing(.vertexExamined)`.
    public enum EventCases {
        /// Selects vertices of the first graph as they look for a partner.
        public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
            .vertexExamined
        }
        /// Selects pairs as they are tried.
        public static var mappingTried: AlgorithmEventCase<Event, VertexPair> {
            .init {
                guard case .mappingTried(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects the complete mapping.
        public static var mappingFound: AlgorithmEventCase<Event, [Vertex: Vertex]> {
            .init {
                guard case .mappingFound(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects pairs that the search gave up.
        public static var mappingBacktracked: AlgorithmEventCase<Event, VertexPair> {
            .init {
                guard case .mappingBacktracked(let value) = $0 else { return nil }
                return value
            }
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    /// VF2 (Vento-Foggia) algorithm for graph isomorphism.
    /// This is a state-space search algorithm that explores possible vertex mappings
    /// between two graphs in a systematic way.
    ///
    /// When many candidates fail, the search divides the vertices into classes by their neighbors and only tries
    /// candidates from the same class. It still finds the same mapping. An observed search skips this step,
    /// so its events show every candidate, but it can take much longer.
    ///
    /// - Complexity: O(V! * V) in the worst case, but much better in practice
    public struct VF2<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline var rules = IsomorphismRules<Graph>()

        /// Requires every mapped pair of vertices to satisfy this predicate.
        @inlinable
        public func matchingVertices(_ match: @escaping (Vertex, Vertex) -> Bool) -> Self {
            var copy = self
            copy.rules.vertex = rules.combining(rules.vertex, with: match)
            return copy
        }

        /// Requires a one-to-one pairing of compatible edges, including parallel edges and loops.
        @inlinable
        public func matchingEdges(_ match: @escaping (Edge, Edge) -> Bool) -> Self {
            var copy = self
            copy.rules.edge = rules.combining(rules.edge, with: match)
            return copy
        }

        /// Creates a new VF2 isomorphism algorithm.
        @inlinable
        public init() {}

        /// Determines if two graphs are isomorphic using VF2 algorithm.
        ///
        /// - Parameters:
        ///   - graph1: The first graph
        ///   - graph2: The second graph
        ///   - observation: An optional observation to observe the algorithm progress
        /// - Returns: True if the graphs are isomorphic, false otherwise
        @inlinable
        public func areIsomorphic(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>? = nil) -> Bool {
            return findIsomorphism(graph1, graph2, observation: observation) != nil
        }

        /// Finds an isomorphism mapping between two graphs using VF2 algorithm.
        ///
        /// - Parameters:
        ///   - graph1: The first graph
        ///   - graph2: The second graph
        ///   - observation: An optional observation to observe the algorithm progress
        /// - Returns: A mapping from vertices of graph1 to vertices of graph2, or nil if not isomorphic
        @inlinable
        public func findIsomorphism(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>? = nil) -> [Vertex: Vertex]? {
            return IsomorphismSearch<Graph>.find(graph1, graph2, rules: rules, observation: observation)
        }
    }

    extension VF2.VertexPair: Sendable where Graph.VertexDescriptor: Sendable {}
    extension VF2.Event: Sendable where Graph.VertexDescriptor: Sendable {}

    extension VF2: AlgorithmObserving {}
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_ISOMORPHISM
    @available(*, unavailable, message: "Enable the \"Isomorphism\" trait of swift-graphs in Package.swift.")
#endif
extension VF2.Event: VertexExaminedEvent {
    @inlinable
    public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
        guard case .vertexExamined(let vertex) = event else { return nil }
        return vertex
    }
}
