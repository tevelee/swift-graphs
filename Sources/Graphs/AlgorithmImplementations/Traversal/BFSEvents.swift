extension BreadthFirstSearch {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// An event emitted synchronously while breadth-first search advances.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// The search reached a vertex for the first time and queued it.
        case vertexDiscovered(Vertex)
        /// A vertex left the queue, and its edges are about to be read.
        case vertexExamined(Vertex)
        /// An outgoing edge was read, before the search looks at its destination.
        case edgeExamined(Edge)
        /// An edge led to a new vertex. Sent after that vertex is discovered.
        case treeEdgeTraversed(Edge)
        /// An edge led to a vertex that was already discovered. Follows `grayTargetEdgeTraversed` or `blackTargetEdgeTraversed`.
        case nonTreeEdgeTraversed(Edge)
        /// An edge led to a discovered vertex that is not finished.
        case grayTargetEdgeTraversed(Edge)
        /// An edge led to a finished vertex.
        case blackTargetEdgeTraversed(Edge)
        /// Every outgoing edge of a vertex has been read.
        case vertexFinished(Vertex)
    }

    /// Named selectors for breadth-first-search events.
    public enum EventCases {
        /// Selects vertices as the search discovers them.
        public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexDiscovered(let value) = $0 { value } else { nil } } }
        /// Selects vertices as they leave the queue.
        public static var vertexExamined: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexExamined(let value) = $0 { value } else { nil } } }
        /// Selects examined edges.
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> { .init { if case .edgeExamined(let value) = $0 { value } else { nil } } }
        /// Selects edges that lead to new vertices.
        public static var treeEdgeTraversed: AlgorithmEventCase<Event, Edge> { .init { if case .treeEdgeTraversed(let value) = $0 { value } else { nil } } }
        /// Selects edges to vertices that were already discovered.
        public static var nonTreeEdgeTraversed: AlgorithmEventCase<Event, Edge> {
            .init { if case .nonTreeEdgeTraversed(let value) = $0 { value } else { nil } }
        }
        /// Selects edges to discovered vertices that are not finished.
        public static var grayTargetEdgeTraversed: AlgorithmEventCase<Event, Edge> {
            .init { if case .grayTargetEdgeTraversed(let value) = $0 { value } else { nil } }
        }
        /// Selects edges to finished vertices.
        public static var blackTargetEdgeTraversed: AlgorithmEventCase<Event, Edge> {
            .init { if case .blackTargetEdgeTraversed(let value) = $0 { value } else { nil } }
        }
        /// Selects vertices as the search finishes them.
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
        public let context: BreadthFirstSearchVisits<Graph>.Visit

        @inlinable
        init(from: Vertex, to: Vertex, via: Edge, context: BreadthFirstSearchVisits<Graph>.Visit) {
            self.from = from
            self.to = to
            self.via = via
            self.context = context
        }
    }
}

extension BreadthFirstSearch.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

extension BreadthFirstSearch.Event: VertexDiscoveredEvent, VertexExaminedEvent, VertexFinishedEvent, EdgeExaminedEvent {
    /// Returns a finished vertex carried by the event.
    @inlinable
    public static func finishedVertex(from event: Self) -> Graph.VertexDescriptor? {
        guard case .vertexFinished(let vertex) = event else { return nil }
        return vertex
    }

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
