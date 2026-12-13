import DequeModule

/// BFS-based algorithm for checking if a graph is bipartite.
public struct BFSBipartitePropertyAlgorithm<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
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

    /// Creates a new BFS-based bipartite property algorithm.
    @inlinable
    public init() {}

    /// Checks if the graph is bipartite using BFS.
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
        // The indexed bipartition already colors components breadth first. Only
        // observers need the original edge descriptors on the reverse incidences.
        guard let observation else { return graph.bipartition() != nil }
        let weak = WeakIncidenceGraph(graph)
        var colors = SparsePropertyMap<Vertex, Int>()
        var queue = Deque<(Vertex, Int)>()
        for root in graph.vertices() where colors[root] == nil {
            colors[root] = 1
            observation.receive(.colorAssigned(.init(vertex: root, color: 1)))
            queue.append((root, 1))

            while let (vertex, color) = queue.popFirst() {
                observation.receive(.vertexExamined(vertex))
                let opposite = color == 1 ? 2 : 1
                for (_, neighbor, edge) in weak.outgoingEdges(of: vertex) {
                    observation.receive(.edgeExamined(edge))
                    if let assigned = colors[neighbor] {
                        guard assigned == color else { continue }
                        observation.receive(.colorConflictDetected(.init(first: vertex, second: neighbor, color: color)))
                        return false
                    }
                    colors[neighbor] = opposite
                    observation.receive(.colorAssigned(.init(vertex: neighbor, color: opposite)))
                    queue.append((neighbor, opposite))
                }
            }
        }

        return true
    }
}

extension BFSBipartitePropertyAlgorithm.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
