extension DFS {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// An event emitted synchronously while depth-first search advances.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event {
        case vertexDiscovered(Vertex)
        case vertexExamined(Vertex)
        /// An outgoing incidence examined in adjacency order when its vertex is expanded.
        case edgeExamined(Edge)
        /// The accepted edge that discovers a child in this DFS tree.
        case treeEdgeTraversed(Edge)
        /// An edge to a vertex on the active DFS stack, including a self-loop.
        case backEdgeTraversed(Edge)
        /// A non-tree edge to a finished descendant of the current vertex.
        case forwardEdgeTraversed(Edge)
        /// An edge to a finished vertex outside the current vertex’s descendants.
        case crossEdgeTraversed(Edge)
        case vertexFinished(Vertex)
    }

    /// Named selectors for depth-first-search events.
    public enum EventCases {
        public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexDiscovered(let value) = $0 { value } else { nil } } }
        public static var vertexExamined: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexExamined(let value) = $0 { value } else { nil } } }
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> { .init { if case .edgeExamined(let value) = $0 { value } else { nil } } }
        public static var treeEdgeTraversed: AlgorithmEventCase<Event, Edge> { .init { if case .treeEdgeTraversed(let value) = $0 { value } else { nil } } }
        public static var backEdgeTraversed: AlgorithmEventCase<Event, Edge> { .init { if case .backEdgeTraversed(let value) = $0 { value } else { nil } } }
        public static var forwardEdgeTraversed: AlgorithmEventCase<Event, Edge> {
            .init { if case .forwardEdgeTraversed(let value) = $0 { value } else { nil } }
        }
        public static var crossEdgeTraversed: AlgorithmEventCase<Event, Edge> { .init { if case .crossEdgeTraversed(let value) = $0 { value } else { nil } } }
        public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexFinished(let value) = $0 { value } else { nil } } }
    }

    /// A candidate tree edge presented to a traversal policy.
    public struct TraversalCandidate {
        public let from: Vertex
        public let to: Vertex
        public let via: Edge
        public let context: DFSVisits<Graph>.Visit

        @inlinable
        public init(from: Vertex, to: Vertex, via: Edge, context: DFSVisits<Graph>.Visit) {
            self.from = from
            self.to = to
            self.via = via
            self.context = context
        }
    }
}

extension DFS.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

extension DFS.Event: VertexDiscoveredEvent, VertexExaminedEvent, EdgeExaminedEvent {
    @inlinable
    public static func discoveredVertex(from event: Self) -> Graph.VertexDescriptor? {
        guard case .vertexDiscovered(let vertex) = event else { return nil }
        return vertex
    }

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
