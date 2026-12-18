/// DFS-based algorithm for checking if a graph is bipartite.
public struct DFSBipartitePropertyAlgorithm<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
    public typealias Vertex = Graph.VertexDescriptor
    public typealias Edge = Graph.EdgeDescriptor

    public struct ColorAssignment {
        public let vertex: Vertex
        public let color: Int

        public init(vertex: Vertex, color: Int) {
            self.vertex = vertex
            self.color = color
        }
    }

    public struct ColorConflict {
        public let first: Vertex
        public let second: Vertex
        public let color: Int

        public init(first: Vertex, second: Vertex, color: Int) {
            self.first = first
            self.second = second
            self.color = color
        }
    }

    public enum Event {
        case colorAssigned(ColorAssignment)
        case vertexExamined(Vertex)
        case edgeExamined(Edge)
        case colorConflictDetected(ColorConflict)
    }

    public enum EventCases {
        public static var colorAssigned: AlgorithmEventCase<Event, ColorAssignment> {
            .init {
                guard case .colorAssigned(let value) = $0 else { return nil }
                return value
            }
        }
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
                WeakIncidenceGraph(graph),
                roots: graph.vertices(),
                vertex: { $0 },
                edge: { $0 },
                observation: observation,
                assign: assign
            )
        }
        guard let index = WeakIncidenceIndex(graph, retainingEdges: observation != nil) else { return false }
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
        var forest = DepthFirstSearch<Weak>.Forest(graph: weak, observation: nil)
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

extension DFSBipartitePropertyAlgorithm.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
