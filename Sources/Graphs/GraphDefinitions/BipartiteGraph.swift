/// A protocol for bipartite graphs that can be partitioned into two disjoint sets.
///
/// A bipartite graph is a graph whose vertices can be divided into two disjoint sets
/// such that every edge connects a vertex in one set to a vertex in the other set.
/// This property enables efficient matching algorithms and other specialized operations.
public protocol BipartiteGraph<VertexDescriptor, EdgeDescriptor>: Graph where VertexDescriptor: Hashable {
    /// The type of sequence returned when querying vertices in a partition.
    associatedtype PartitionVertices: Sequence<VertexDescriptor>

    /// Returns all vertices in the left partition.
    ///
    /// - Returns: A sequence of vertex descriptors in the left partition
    func leftPartition() -> PartitionVertices

    /// Returns all vertices in the right partition.
    ///
    /// - Returns: A sequence of vertex descriptors in the right partition
    func rightPartition() -> PartitionVertices

    /// Determines which partition a vertex belongs to.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: The partition the vertex belongs to, or `nil` if not found
    func partition(of vertex: VertexDescriptor) -> BipartitePartition?

}

/// Represents the two partitions of a bipartite graph.
public enum BipartitePartition: CaseIterable, Sendable {
    /// The left partition of the bipartite graph.
    case left

    /// The right partition of the bipartite graph.
    case right

    /// Returns the opposite partition.
    ///
    /// - Returns: The opposite partition (left becomes right, right becomes left)
    @inlinable
    public var opposite: BipartitePartition {
        switch self {
            case .left: return .right
            case .right: return .left
        }
    }
}

extension BipartiteGraph {
    /// Lists the left partition followed by the right, opening each side only when needed.
    ///
    /// The sequence retains the graph. Each traversal requests the partitions it reaches.
    /// Keep the graph stable during iteration. A single-pass partition remains single-pass.
    @inlinable
    public func allVertices() -> some Sequence<VertexDescriptor> {
        let cancellation = GraphCancellation(Self.self)
        let start = (next: Optional(BipartitePartition.left), current: Optional<PartitionVertices.Iterator>.none)
        return sequence(state: start) { state -> VertexDescriptor? in
            while !cancellation.hasRunOut {
                if let vertex = state.current?.next() {
                    return cancellation.hasRunOut ? nil : vertex
                }
                // The left iterator can cancel while returning nil. Check before opening the right side.
                guard let side = state.next, let members = cancellation.checkedRead(side == .left ? leftPartition() : rightPartition()) else { return nil }
                state.next = side == .left ? .right : nil
                state.current = members.makeIterator()
            }
            return nil
        }
    }
}

/// A protocol for mutable bipartite graphs that support adding vertices to specific partitions.
public protocol MutableBipartiteGraph<VertexDescriptor, EdgeDescriptor>: BipartiteGraph, MutableGraph {
    /// Adds a new vertex to the specified partition.
    ///
    /// - Parameter partition: The partition to add the vertex to
    /// - Returns: The descriptor of the newly added vertex
    @discardableResult
    mutating func addVertex(to partition: BipartitePartition) -> VertexDescriptor

    /// Moves a vertex from one partition to another.
    ///
    /// Moving a vertex to the other partition removes its edges: its neighbors are all in that
    /// partition, so each edge would join two vertices of the same partition. Does nothing if the
    /// vertex is not in the graph.
    ///
    /// - Parameters:
    ///   - vertex: The vertex to move
    ///   - newPartition: The partition to move the vertex to
    mutating func move(vertex: VertexDescriptor, to newPartition: BipartitePartition)
}

// MARK: - Bipartiteness Checking for IncidenceGraph

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Attempts to partition the graph into two sets, treating each edge as a constraint in either direction.
    /// The first vertex of each weak component starts in the left partition.
    ///
    /// - Returns: A bipartition if the graph is bipartite, `nil` otherwise
    /// - Complexity: O(V + E)
    @inlinable
    public func bipartition() -> (left: [VertexDescriptor], right: [VertexDescriptor])? {
        bipartition(using: .bfs())
    }
}
