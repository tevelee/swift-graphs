extension BFS {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// An event emitted synchronously while breadth-first search advances.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event {
        case vertexDiscovered(Vertex)
        case vertexExamined(Vertex)
        case edgeExamined(Edge)
        case treeEdgeTraversed(Edge)
        case nonTreeEdgeTraversed(Edge)
        case grayTargetEdgeTraversed(Edge)
        case blackTargetEdgeTraversed(Edge)
        case vertexFinished(Vertex)
    }

    /// Named selectors for breadth-first-search events.
    public enum EventCases {
        public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexDiscovered(let value) = $0 { value } else { nil } } }
        public static var vertexExamined: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexExamined(let value) = $0 { value } else { nil } } }
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> { .init { if case .edgeExamined(let value) = $0 { value } else { nil } } }
        public static var treeEdgeTraversed: AlgorithmEventCase<Event, Edge> { .init { if case .treeEdgeTraversed(let value) = $0 { value } else { nil } } }
        public static var nonTreeEdgeTraversed: AlgorithmEventCase<Event, Edge> {
            .init { if case .nonTreeEdgeTraversed(let value) = $0 { value } else { nil } }
        }
        public static var grayTargetEdgeTraversed: AlgorithmEventCase<Event, Edge> {
            .init { if case .grayTargetEdgeTraversed(let value) = $0 { value } else { nil } }
        }
        public static var blackTargetEdgeTraversed: AlgorithmEventCase<Event, Edge> {
            .init { if case .blackTargetEdgeTraversed(let value) = $0 { value } else { nil } }
        }
        public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexFinished(let value) = $0 { value } else { nil } } }
    }

    /// A candidate tree edge presented to a traversal policy.
    public struct TraversalCandidate {
        public let from: Vertex
        public let to: Vertex
        public let via: Edge
        public let context: BFSVisits<Graph>.Visit

        @inlinable
        public init(from: Vertex, to: Vertex, via: Edge, context: BFSVisits<Graph>.Visit) {
            self.from = from
            self.to = to
            self.via = via
            self.context = context
        }
    }
}

extension BFS.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

extension BFS.Event: VertexDiscoveredEvent, VertexExaminedEvent, EdgeExaminedEvent {
    /// Returns a discovered vertex carried by the event.
    @inlinable
    public static func discoveredVertex(from event: Self) -> Graph.VertexDescriptor? {
        guard case .vertexDiscovered(let vertex) = event else { return nil }
        return vertex
    }

    /// Returns an examined vertex carried by the event.
    @inlinable
    public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
        guard case .vertexExamined(let vertex) = event else { return nil }
        return vertex
    }

    /// Returns an examined edge carried by the event.
    @inlinable
    public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
        guard case .edgeExamined(let edge) = event else { return nil }
        return edge
    }
}
