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
            for edge in graph.outgoingEdges(of: vertex) {
                guard let successor = graph.destination(of: edge) else { continue }
                if observation != nil { edges.append(edge) }
                guard let target = position[successor] else { return false }
                successorPositions.append(target)
            }
            successorStart.append(successorPositions.count)
        }

        // The same layout for predecessors, filled by a counting sort on the edge targets.
        var predecessorStart = Array(repeating: 0, count: members.count + 1)
        for target in successorPositions { predecessorStart[target + 1] += 1 }
        for target in members.indices { predecessorStart[target + 1] += predecessorStart[target] }
        var predecessorPositions = Array(repeating: 0, count: successorPositions.count)
        var reversedSlots = Array(repeating: 0, count: edges.count)
        var nextSlot = predecessorStart
        for source in members.indices {
            for slot in successorStart[source] ..< successorStart[source + 1] {
                let target = successorPositions[slot]
                if observation != nil { reversedSlots[nextSlot[target]] = slot }
                predecessorPositions[nextSlot[target]] = source
                nextSlot[target] += 1
            }
        }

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
            discover(root, on: .left)
            while examined < order.count {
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
                    observation?.receive(.edgeExamined(edges[slot]))
                    if !accept(successorPositions[slot]) { return false }
                }
                for slot in predecessorStart[current] ..< predecessorStart[current + 1] {
                    observation?.receive(.edgeExamined(edges[reversedSlots[slot]]))
                    if !accept(predecessorPositions[slot]) { return false }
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
