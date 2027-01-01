/// Single-pass DFS-based algorithm for checking if a graph is a tree.
public struct SinglePassTreeProperty<Graph: IncidenceGraph & VertexListGraph>: Sendable where Graph.VertexDescriptor: Hashable {
    /// The vertices of the checked graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edges of the checked graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// The number of edges that a tree needs and the number in the graph.
    public struct EdgeCount {
        /// One edge less than there are vertices.
        public let expected: Int
        /// The number of edges in the graph.
        public let actual: Int

        @usableFromInline init(expected: Int, actual: Int) {
            self.expected = expected
            self.actual = actual
        }
    }

    /// An event emitted while the depth-first check for a tree runs.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// The number of edges was compared with the number that a tree needs.
        case edgeCountChecked(EdgeCount)
        /// The number of edges rules out a tree. This is the last event.
        case edgeCountMismatchDetected(EdgeCount)
        /// The search reached a vertex for the first time.
        case vertexDiscovered(Vertex)
        /// An edge is about to be followed or skipped.
        case edgeExamined(Edge)
        /// This edge closes a cycle.
        case backEdgeTraversed(Edge)
        /// The search finished. True means that it reached every vertex.
        case connectivityDetermined(Bool)
        /// The search finished. True means that it found no cycle.
        case acyclicityDetermined(Bool)
    }

    /// Selects one kind of event for `.observing`, such as `EventCases.edgeCountChecked`.
    public enum EventCases {
        /// Selects the comparison of edge counts.
        public static var edgeCountChecked: AlgorithmEventCase<Event, EdgeCount> {
            .init {
                guard case .edgeCountChecked(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects an edge count that rules out a tree.
        public static var edgeCountMismatchDetected: AlgorithmEventCase<Event, EdgeCount> {
            .init {
                guard case .edgeCountMismatchDetected(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects vertices as the search discovers them.
        public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> {
            .vertexDiscovered
        }
        /// Selects examined edges.
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
            .edgeExamined
        }
        /// Selects edges that close a cycle.
        public static var backEdgeTraversed: AlgorithmEventCase<Event, Edge> {
            .init {
                guard case .backEdgeTraversed(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects whether the search reached every vertex.
        public static var connectivityDetermined: AlgorithmEventCase<Event, Bool> {
            .init {
                guard case .connectivityDetermined(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects whether the search found no cycle.
        public static var acyclicityDetermined: AlgorithmEventCase<Event, Bool> {
            .init {
                guard case .acyclicityDetermined(let value) = $0 else { return nil }
                return value
            }
        }
    }

    /// Creates a new single-pass DFS-based tree property algorithm.
    @inlinable
    public init() {}

    /// Checks if the graph is a tree using a single DFS pass.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional observation of the algorithm progress
    /// - Returns: `true` if the graph is a tree, `false` otherwise
    @inlinable
    public func isTree(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        graph.checkTree(
            observing: observation != nil,
            checked: { observation?.receive(.edgeCountChecked(.init(expected: $0, actual: $1))) },
            mismatch: { observation?.receive(.edgeCountMismatchDetected(.init(expected: $0, actual: $1))) },
            fromRoot: { root, vertices, selection in
                if let selection { return isTree(in: selection, from: root, vertices: vertices, observation: observation) }
                return isTree(in: graph, from: root, vertices: vertices, observation: observation)
            }
        )
    }

    @inlinable
    func isTree<Input: IncidenceGraph>(
        in graph: Input,
        from root: Graph.VertexDescriptor,
        vertices: TreeVertices<Graph.VertexDescriptor>,
        observation: AlgorithmObservation<Event>?
    ) -> Bool where Input.VertexDescriptor == Vertex, Input.EdgeDescriptor == Edge {
        // Single DFS pass to check both connectivity and acyclicity
        var hasCycle = false
        var verticesVisited = 0

        let treeObservation = AlgorithmObservation<DepthFirstSearch<Input>.Event> { event in
            switch event {
                case .vertexDiscovered(let vertex):
                    verticesVisited += 1
                    observation?.receive(.vertexDiscovered(vertex))
                case .edgeExamined(let edge):
                    observation?.receive(.edgeExamined(edge))
                default:
                    break
            }
        }

        let tracking = graph.observingCycleEdges(treeObservation) { edge in
            hasCycle = true
            observation?.receive(.backEdgeTraversed(edge))
        }
        guard !graph.hasRunOut else { return false }

        let visits = graph.search(from: root, using: vertices.restricting(DepthFirstSearch<Input>()))
        var iterator = visits.makeIterator(observation: tracking)
        while iterator.next() != nil {}

        guard !graph.hasRunOut else { return false }
        observation?.receive(.connectivityDetermined(verticesVisited == vertices.count))
        guard !graph.hasRunOut else { return false }
        observation?.receive(.acyclicityDetermined(!hasCycle))
        return !graph.hasRunOut && verticesVisited == vertices.count && !hasCycle
    }
}

extension SinglePassTreeProperty.EdgeCount: Sendable {}
extension SinglePassTreeProperty.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

extension SinglePassTreeProperty.Event: VertexDiscoveredEvent, EdgeExaminedEvent {
    @inlinable
    public static func discoveredVertex(from event: Self) -> Graph.VertexDescriptor? {
        guard case .vertexDiscovered(let vertex) = event else { return nil }
        return vertex
    }

    @inlinable
    public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
        guard case .edgeExamined(let edge) = event else { return nil }
        return edge
    }
}
