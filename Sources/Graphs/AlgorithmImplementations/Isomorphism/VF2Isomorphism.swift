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

        public struct VertexPair {
            public let first: Vertex
            public let second: Vertex

            @inlinable
            public init(first: Vertex, second: Vertex) {
                self.first = first
                self.second = second
            }
        }

        public enum Event {
            case vertexExamined(Vertex)
            case edgeExamined(Edge)
            case mappingTried(VertexPair)
            case mappingFound([Vertex: Vertex])
            case mappingBacktracked(VertexPair)
        }

        public enum EventCases {
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var mappingTried: AlgorithmEventCase<Event, VertexPair> {
                .init {
                    guard case .mappingTried(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var mappingFound: AlgorithmEventCase<Event, [Vertex: Vertex]> {
                .init {
                    guard case .mappingFound(let value) = $0 else { return nil }
                    return value
                }
            }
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
            copy.rules.vertex = { [previous = rules.vertex] a, b in (previous?(a, b) ?? true) && match(a, b) }
            return copy
        }

        /// Requires a one-to-one pairing of compatible edges, including parallel edges and loops.
        public func matchingEdges(_ match: @escaping (Edge, Edge) -> Bool) -> Self {
            var copy = self
            copy.rules.edge = { [previous = rules.edge] a, b in (previous?(a, b) ?? true) && match(a, b) }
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
            guard IsomorphismSearch<Graph>.sameSize(graph1, graph2) else { return nil }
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
