extension DepthFirstSearch {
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
        public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .init { if case .vertexFinished(let value) = $0 { value } else { nil } } }
    }
}
