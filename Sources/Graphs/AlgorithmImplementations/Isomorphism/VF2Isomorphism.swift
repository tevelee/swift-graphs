#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// VF2 (Vento-Foggia) algorithm for graph isomorphism.
    /// This is a state-space search algorithm that explores possible vertex mappings
    /// between two graphs in a systematic way.
    ///
    /// - Complexity: O(V! * V) in the worst case, but much better in practice
    public struct VF2Isomorphism<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> where Graph.VertexDescriptor: Hashable {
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
            public init(first: Vertex, second: Vertex) {
                self.first = first
                self.second = second
            }
        }

        /// An event emitted while the VF2 search runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event {
            /// A vertex of the first graph is about to look for its partner.
            case vertexExamined(Vertex)
            /// Not sent. The search compares whole neighborhoods, so observe `mappingTried` instead.
            case edgeExamined(Edge)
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
            /// Selects nothing, because the search compares whole neighborhoods. Observe `mappingTried` instead.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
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

        @usableFromInline var rules = IsomorphismRules<Graph>()

        /// Requires every mapped pair of vertices to satisfy this predicate.
        public func matchingVertices(_ match: @escaping (Vertex, Vertex) -> Bool) -> Self {
            var copy = self
            copy.rules.vertex = rules.combining(rules.vertex, with: match)
            return copy
        }

        /// Requires a one-to-one pairing of compatible edges, including parallel edges and loops.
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

    extension VF2Isomorphism: AlgorithmObserving {}
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension VF2Isomorphism.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
