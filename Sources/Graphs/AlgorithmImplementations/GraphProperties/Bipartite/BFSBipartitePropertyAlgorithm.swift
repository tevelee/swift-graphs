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

    /// Colors vertices in traversal order and reports conflicts on the original edges.
    @inlinable
    public func color(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?,
        assign: (Vertex, BipartitePartition) -> Void
    ) -> Bool {
        let cancellation = GraphCancellation(Graph.self)
        guard !cancellation.hasRunOut, let index = WeakIncidenceIndex(graph, retainingEdges: observation != nil) else { return false }
        let members = index.members
        let edges = index.edges
        let successorStart = index.successorStart
        let successorPositions = index.successorPositions
        let incoming = index.incoming
        var color = [BipartitePartition?](repeating: nil, count: members.count)
        var order: [Int] = []
        order.reserveCapacity(members.count)
        var examined = 0

        func discover(_ index: Int, on side: BipartitePartition) {
            color[index] = side
            order.append(index)
            assign(members[index], side)
            guard !cancellation.hasRunOut else { return }
            observation?.receive(.colorAssigned(.init(vertex: members[index], color: side == .left ? 1 : 2)))
        }

        for root in members.indices where color[root] == nil {
            guard !cancellation.hasRunOut else { return false }
            discover(root, on: .left)
            while examined < order.count {
                guard !cancellation.hasRunOut else { return false }
                let current = order[examined]
                examined += 1
                observation?.receive(.vertexExamined(members[current]))
                guard let side = color[current] else { return false }

                func accept(_ neighbor: Int) -> Bool {
                    guard !cancellation.hasRunOut else { return false }
                    if color[neighbor] == nil { discover(neighbor, on: side.opposite) }
                    guard color[neighbor] == side else { return true }
                    observation?.receive(.colorConflictDetected(.init(first: members[current], second: members[neighbor], color: side == .left ? 1 : 2)))
                    return false
                }
                for slot in successorStart[current] ..< successorStart[current + 1] {
                    guard !cancellation.hasRunOut else { return false }
                    observation?.receive(.edgeExamined(edges[slot]))
                    if !accept(successorPositions[slot]) { return false }
                }
                for slot in incoming.starts[current] ..< incoming.starts[current + 1] {
                    guard !cancellation.hasRunOut else { return false }
                    observation?.receive(.edgeExamined(edges[incoming.slots[slot]]))
                    if !accept(incoming.sources[slot]) { return false }
                }
            }
        }
        return !cancellation.hasRunOut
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
