/// Single-pass DFS-based algorithm for checking if a graph is a tree.
public struct DFSTreeProperty<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>: Sendable where Graph.VertexDescriptor: Hashable {
    /// The vertices of the checked graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edges of the checked graph.
    public typealias Edge = Graph.EdgeDescriptor

    public struct EdgeCount {
        public let expected: Int
        public let actual: Int

        @usableFromInline init(expected: Int, actual: Int) {
            self.expected = expected
            self.actual = actual
        }
    }

    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event {
        case edgeCountChecked(EdgeCount)
        case edgeCountMismatchDetected(EdgeCount)
        case vertexDiscovered(Vertex)
        case edgeExamined(Edge)
        case backEdgeTraversed(Edge)
        case connectivityDetermined(Bool)
        case acyclicityDetermined(Bool)
    }

    public enum EventCases {
        public static var edgeCountChecked: AlgorithmEventCase<Event, EdgeCount> {
            .init {
                guard case .edgeCountChecked(let value) = $0 else { return nil }
                return value
            }
        }
        public static var edgeCountMismatchDetected: AlgorithmEventCase<Event, EdgeCount> {
            .init {
                guard case .edgeCountMismatchDetected(let value) = $0 else { return nil }
                return value
            }
        }
        public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> {
            .vertexDiscovered
        }
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
            .edgeExamined
        }
        public static var backEdgeTraversed: AlgorithmEventCase<Event, Edge> {
            .init {
                guard case .backEdgeTraversed(let value) = $0 else { return nil }
                return value
            }
        }
        public static var connectivityDetermined: AlgorithmEventCase<Event, Bool> {
            .init {
                guard case .connectivityDetermined(let value) = $0 else { return nil }
                return value
            }
        }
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
            fromRoot: { root, count, selection in
                if let selection { return isTree(in: selection, from: root, count: count, observation: observation) }
                return isTree(in: graph, from: root, count: count, observation: observation)
            }
        )
    }

    @inlinable
    func isTree<Input: IncidenceGraph>(
        in graph: Input,
        from root: Graph.VertexDescriptor,
        count: Int,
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

        var iterator = DepthFirstSearch(on: graph, from: root)
            .makeIterator(observation: tracking)
        while iterator.next() != nil {}

        guard !graph.hasRunOut else { return false }
        observation?.receive(.connectivityDetermined(verticesVisited == count))
        guard !graph.hasRunOut else { return false }
        observation?.receive(.acyclicityDetermined(!hasCycle))
        return !graph.hasRunOut && verticesVisited == count && !hasCycle
    }
}

extension DFSTreeProperty.Event: VertexDiscoveredEvent, EdgeExaminedEvent {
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
