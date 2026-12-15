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

    /// Index the original edge slots by destination for the reverse pass.
    @usableFromInline struct Incoming {
        @usableFromInline var starts: [Int]
        @usableFromInline var sources: [Int] = []
        @usableFromInline var slots: [Int] = []

        @inlinable
        init?(in graph: Graph, starts outgoing: [Int], targets: [Int], observing: Bool) {
            starts = Array(repeating: 0, count: outgoing.count)
            // Undirected graphs already supply the reverse incidence at the other endpoint.
            guard !graph.isUndirected else { return }
            for target in targets { starts[target + 1] += 1 }
            for vertex in outgoing.indices.dropLast() { starts[vertex + 1] += starts[vertex] }
            sources = Array(repeating: 0, count: targets.count)
            if observing { slots = Array(repeating: 0, count: targets.count) }
            var next = starts
            for source in outgoing.indices.dropLast() {
                guard !graph.hasRunOut else { return nil }
                for slot in outgoing[source] ..< outgoing[source + 1] {
                    let target = targets[slot]
                    if observing { slots[next[target]] = slot }
                    sources[next[target]] = source
                    next[target] += 1
                }
            }
        }
    }

    /// Colors vertices in traversal order and reports conflicts on the original edges.
    @inlinable
    public func color(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?,
        assign: (Vertex, BipartitePartition) -> Void
    ) -> Bool {
        var members: [Vertex] = []
        var position: [Vertex: Int] = [:]
        for vertex in graph.vertices() where position[vertex] == nil {
            position[vertex] = members.count
            members.append(vertex)
        }

        // The vertex at position `p` has its successors at `successorStart[p] ..< successorStart[p + 1]`.
        // Flat arrays of positions avoid an array and repeated hashing for each vertex.
        // Retain original descriptors only when the caller observes edge events.
        var edges: [Edge] = []
        var successorPositions: [Int] = []
        var successorStart = [0]
        for vertex in members {
            guard !graph.hasRunOut else { return false }
            for edge in graph.outgoingEdges(of: vertex) {
                guard let successor = graph.destination(of: edge) else { continue }
                if observation != nil { edges.append(edge) }
                guard let target = position[successor] else { return false }
                successorPositions.append(target)
            }
            successorStart.append(successorPositions.count)
        }

        guard
            let incoming = Incoming(
                in: graph,
                starts: successorStart,
                targets: successorPositions,
                observing: observation != nil
            )
        else { return false }

        var color = [BipartitePartition?](repeating: nil, count: members.count)
        var order: [Int] = []
        order.reserveCapacity(members.count)
        var examined = 0

        func discover(_ index: Int, on side: BipartitePartition) {
            color[index] = side
            order.append(index)
            assign(members[index], side)
            observation?.receive(.colorAssigned(.init(vertex: members[index], color: side == .left ? 1 : 2)))
        }

        for root in members.indices where color[root] == nil {
            guard !graph.hasRunOut else { return false }
            discover(root, on: .left)
            while examined < order.count {
                guard !graph.hasRunOut else { return false }
                let current = order[examined]
                examined += 1
                observation?.receive(.vertexExamined(members[current]))
                guard let side = color[current] else { return false }

                func accept(_ neighbor: Int) -> Bool {
                    if color[neighbor] == nil { discover(neighbor, on: side.opposite) }
                    guard color[neighbor] == side else { return true }
                    observation?.receive(.colorConflictDetected(.init(first: members[current], second: members[neighbor], color: side == .left ? 1 : 2)))
                    return false
                }
                for slot in successorStart[current] ..< successorStart[current + 1] {
                    guard !graph.hasRunOut else { return false }
                    observation?.receive(.edgeExamined(edges[slot]))
                    if !accept(successorPositions[slot]) { return false }
                }
                for slot in incoming.starts[current] ..< incoming.starts[current + 1] {
                    guard !graph.hasRunOut else { return false }
                    observation?.receive(.edgeExamined(edges[incoming.slots[slot]]))
                    if !accept(incoming.sources[slot]) { return false }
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
