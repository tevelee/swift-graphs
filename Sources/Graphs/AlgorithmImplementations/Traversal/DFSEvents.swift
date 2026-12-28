extension DepthFirstSearch {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// An event emitted synchronously while depth-first search advances.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// The search reached a vertex for the first time.
        case vertexDiscovered(Vertex)
        /// A vertex is about to supply its outgoing edges. Sent right after its discovery.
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
        /// Every edge of a vertex and of its descendants has been examined.
        case vertexFinished(Vertex)
    }

    /// Named selectors for depth-first-search events.
    public enum EventCases {
        /// Selects ``DepthFirstSearch/Event/vertexDiscovered(_:)`` and its vertex.
        public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexDiscovered(let value) = $0 { value } else { nil } } }
        /// Selects ``DepthFirstSearch/Event/vertexExamined(_:)`` and its vertex.
        public static var vertexExamined: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexExamined(let value) = $0 { value } else { nil } } }
        /// Selects ``DepthFirstSearch/Event/edgeExamined(_:)`` and its edge.
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> { .init { if case .edgeExamined(let value) = $0 { value } else { nil } } }
        /// Selects ``DepthFirstSearch/Event/treeEdgeTraversed(_:)`` and its edge.
        public static var treeEdgeTraversed: AlgorithmEventCase<Event, Edge> { .init { if case .treeEdgeTraversed(let value) = $0 { value } else { nil } } }
        /// Selects ``DepthFirstSearch/Event/backEdgeTraversed(_:)`` and its edge.
        public static var backEdgeTraversed: AlgorithmEventCase<Event, Edge> { .init { if case .backEdgeTraversed(let value) = $0 { value } else { nil } } }
        /// Selects ``DepthFirstSearch/Event/forwardEdgeTraversed(_:)`` and its edge.
        public static var forwardEdgeTraversed: AlgorithmEventCase<Event, Edge> {
            .init { if case .forwardEdgeTraversed(let value) = $0 { value } else { nil } }
        }
        /// Selects ``DepthFirstSearch/Event/crossEdgeTraversed(_:)`` and its edge.
        public static var crossEdgeTraversed: AlgorithmEventCase<Event, Edge> { .init { if case .crossEdgeTraversed(let value) = $0 { value } else { nil } } }
        /// Selects ``DepthFirstSearch/Event/vertexFinished(_:)`` and its vertex.
        public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .vertexFinished }
    }

    /// A candidate tree edge presented to a traversal policy.
    public struct TraversalCandidate {
        /// The vertex being expanded.
        public let from: Vertex
        /// The new vertex that the edge leads to.
        public let to: Vertex
        /// The edge under consideration.
        public let via: Edge
        /// The state of the search at the vertex being expanded.
        public let context: DepthFirstSearchVisits<Graph>.Visit

        @inlinable
        init(from: Vertex, to: Vertex, via: Edge, context: DepthFirstSearchVisits<Graph>.Visit) {
            self.from = from
            self.to = to
            self.via = via
            self.context = context
        }
    }
}

extension DepthFirstSearch.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

extension DepthFirstSearch.Event: VertexDiscoveredEvent, VertexExaminedEvent, VertexFinishedEvent, EdgeExaminedEvent {
    /// Returns a finished vertex carried by the event.
    @inlinable
    public static func finishedVertex(from event: Self) -> Graph.VertexDescriptor? {
        guard case .vertexFinished(let vertex) = event else { return nil }
        return vertex
    }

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
