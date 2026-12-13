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

    /// Checks if the graph is bipartite using DFS.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional observation of the algorithm progress
    /// - Returns: `true` if the graph is bipartite, `false` otherwise
    @inlinable
    public func isBipartite(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        typealias WeakGraph = WeakIncidenceGraph<Graph>
        var forest = DepthFirstSearch<WeakGraph>.Forest(graph: WeakGraph(graph), observation: nil)
        var colors = SparsePropertyMap<Vertex, Int>()
        var conflict: ColorConflict?

        func conflicts(_ incidence: WeakGraph.EdgeDescriptor) -> Bool {
            observation?.receive(.edgeExamined(incidence.edge))
            guard let color = colors[incidence.destination], colors[incidence.source] == color else { return false }
            conflict = .init(first: incidence.source, second: incidence.destination, color: color)
            return true
        }

        for root in graph.vertices() where forest.startTree(at: root) {
            while let step = forest.advance(until: conflicts, allowing: { _, _, _ in true }) {
                guard case .discovered(let vertex, _, let depth) = step else { continue }
                let color = depth.isMultiple(of: 2) ? 1 : 2
                colors[vertex] = color
                observation?.receive(.colorAssigned(.init(vertex: vertex, color: color)))
                observation?.receive(.vertexExamined(vertex))
            }
            if let conflict {
                observation?.receive(.colorConflictDetected(conflict))
                return false
            }
        }
        return true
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
