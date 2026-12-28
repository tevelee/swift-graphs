/// BFS-based algorithm for checking if a graph is bipartite.
public struct BreadthFirstBipartiteProperty<Graph: IncidenceGraph & VertexListGraph>: Sendable where Graph.VertexDescriptor: Hashable {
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

    /// An event emitted while the breadth-first bipartite check runs.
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
        guard !cancellation.hasRunOut, let index = WeakIncidenceIndex(graph, symmetric: graph.isUndirected, retainingEdges: observation != nil) else {
            return false
        }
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

extension BreadthFirstBipartiteProperty.ColorAssignment: Sendable where Graph.VertexDescriptor: Sendable {}
extension BreadthFirstBipartiteProperty.ColorConflict: Sendable where Graph.VertexDescriptor: Sendable {}
extension BreadthFirstBipartiteProperty.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

extension BreadthFirstBipartiteProperty.Event: VertexExaminedEvent, EdgeExaminedEvent, ColorAssignedEvent {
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
