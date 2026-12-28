/// DFS-based algorithm for checking if a graph is bipartite.
public struct DepthFirstBipartiteProperty<Graph: IncidenceGraph & VertexListGraph>: Sendable where Graph.VertexDescriptor: Hashable {
    /// The vertices of the checked graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edges of the checked graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// A vertex and its color.
    public struct ColorAssignment {
        /// The colored vertex.
        public let vertex: Vertex
        /// The color, 1 or 2.
        public let color: Int

        @usableFromInline init(vertex: Vertex, color: Int) {
            self.vertex = vertex
            self.color = color
        }
    }

    /// Two neighbors that have the same color.
    public struct ColorConflict {
        /// The vertex whose neighbors are compared.
        public let first: Vertex
        /// The neighbor with the same color.
        public let second: Vertex
        /// The color, 1 or 2.
        public let color: Int

        @usableFromInline init(first: Vertex, second: Vertex, color: Int) {
            self.first = first
            self.second = second
            self.color = color
        }
    }

    /// An event emitted while the depth-first bipartite check runs.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// A vertex received its color. The first vertex of each component gets color 1.
        case colorAssigned(ColorAssignment)
        /// A colored vertex is about to compare its neighbors.
        case vertexExamined(Vertex)
        /// An edge is about to be checked for equal colors at both ends.
        case edgeExamined(Edge)
        /// Two neighbors have the same color, so the graph is not bipartite. This is the last event.
        case colorConflictDetected(ColorConflict)
    }

    /// Selects one kind of event for `.observing`, such as `EventCases.colorAssigned`.
    public enum EventCases {
        /// Selects color assignments.
        public static var colorAssigned: AlgorithmEventCase<Event, ColorAssignment> {
            .init {
                guard case .colorAssigned(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects vertices whose neighbors are compared.
        public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
            .vertexExamined
        }
        /// Selects examined edges.
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
            .edgeExamined
        }
        /// Selects the conflict that rules out two sides.
        public static var colorConflictDetected: AlgorithmEventCase<Event, ColorConflict> {
            .init {
                guard case .colorConflictDetected(let value) = $0 else { return nil }
                return value
            }
        }
    }

    /// Creates a new DFS-based bipartite property algorithm.
    @inlinable
    public init() {}

    /// Colors vertices in traversal order and reports conflicts on the original edges.
    @inlinable
    public func color(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?,
        assign: (Vertex, BipartitePartition) -> Void
    ) -> Bool {
        guard !graph.hasRunOut else { return false }
        if graph.isUndirected {
            return color(
                SymmetricIncidences(graph),
                roots: graph.vertices(),
                vertex: { $0 },
                edge: { $0 },
                observation: observation,
                assign: assign
            )
        }
        guard let index = WeakIncidenceIndex(graph, symmetric: false, retainingEdges: observation != nil) else { return false }
        return color(
            index,
            roots: index.members.indices,
            vertex: { index.members[$0] },
            edge: index.originalEdge,
            observation: observation,
            assign: assign
        )
    }

    @inlinable
    func color<Weak: IncidenceGraph, Key: Hashable, Label>(
        _ weak: Weak,
        roots: some Sequence<Key>,
        vertex: (Key) -> Vertex,
        edge: (Label) -> Edge,
        observation: AlgorithmObservation<Event>?,
        assign: (Vertex, BipartitePartition) -> Void
    ) -> Bool where Weak.VertexDescriptor == Key, Weak.EdgeDescriptor == (source: Key, destination: Key, edge: Label) {
        let cancellation = GraphCancellation(Graph.self)
        var forest = DepthFirstSearchVisits<Weak>.Forest(graph: weak, observation: nil)
        var colors = SparsePropertyMap<Key, Int>()
        var conflict: ColorConflict?

        func conflicts(_ incidence: Weak.EdgeDescriptor) -> Bool {
            guard !cancellation.hasRunOut else { return true }
            observation?.receive(.edgeExamined(edge(incidence.edge)))
            guard !cancellation.hasRunOut else { return true }
            guard let color = colors[incidence.destination], colors[incidence.source] == color else { return false }
            conflict = .init(first: vertex(incidence.source), second: vertex(incidence.destination), color: color)
            return true
        }

        for root in roots {
            guard !cancellation.hasRunOut else { return false }
            guard forest.startTree(at: root) else { continue }
            while let step = forest.advance(until: conflicts, allowing: { _, _, _ in true }) {
                guard !cancellation.hasRunOut else { return false }
                guard case .discovered(let key, _, let depth) = step else { continue }
                let color = depth.isMultiple(of: 2) ? 1 : 2
                colors[key] = color
                let vertex = vertex(key)
                assign(vertex, color == 1 ? .left : .right)
                guard !cancellation.hasRunOut else { return false }
                observation?.receive(.colorAssigned(.init(vertex: vertex, color: color)))
                guard !cancellation.hasRunOut else { return false }
                observation?.receive(.vertexExamined(vertex))
                guard !cancellation.hasRunOut else { return false }
            }
            if let conflict {
                observation?.receive(.colorConflictDetected(conflict))
                return false
            }
        }
        return !cancellation.hasRunOut
    }
}

extension DepthFirstBipartiteProperty.ColorAssignment: Sendable where Graph.VertexDescriptor: Sendable {}
extension DepthFirstBipartiteProperty.ColorConflict: Sendable where Graph.VertexDescriptor: Sendable {}
extension DepthFirstBipartiteProperty.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

extension DepthFirstBipartiteProperty.Event: VertexExaminedEvent, EdgeExaminedEvent, ColorAssignedEvent {
    /// Returns the vertex and its color, 1 for the left partition or 2 for the right.
    @inlinable
    public static func colorAssignment(from event: Self) -> (vertex: Graph.VertexDescriptor, color: Int)? {
        guard case .colorAssigned(let assignment) = event else { return nil }
        return (assignment.vertex, assignment.color)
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
