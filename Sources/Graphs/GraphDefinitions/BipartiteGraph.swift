import Algorithms

/// A protocol for bipartite graphs that can be partitioned into two disjoint sets.
///
/// A bipartite graph is a graph whose vertices can be divided into two disjoint sets
/// such that every edge connects a vertex in one set to a vertex in the other set.
/// This property enables efficient matching algorithms and other specialized operations.
public protocol BipartiteGraph: Graph where VertexDescriptor: Hashable {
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
public enum BipartitePartition: CaseIterable {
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
    /// Returns all vertices in both partitions.
    ///
    /// - Returns: A sequence containing all vertices from both partitions
    @inlinable
    public func allVertices() -> some Sequence<VertexDescriptor> {
        chain(leftPartition(), rightPartition())
    }
}

/// A protocol for mutable bipartite graphs that support adding vertices to specific partitions.
public protocol MutableBipartiteGraph: BipartiteGraph, MutableGraph {
    /// Adds a new vertex to the specified partition.
    ///
    /// - Parameter partition: The partition to add the vertex to
    /// - Returns: The descriptor of the newly added vertex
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
    /// A compatibility spelling for checking whether ``bipartition()`` succeeds.
    /// Use `isBipartite(using:)` to select a traversal or observe its progress.
    ///
    /// - Returns: `true` if the graph is bipartite, `false` otherwise
    @inlinable
    public func isBipartiteSimple() -> Bool {
        bipartition() != nil
    }

    /// Attempts to partition the graph into two sets, treating each edge as a constraint in either direction.
    /// The first vertex of each weak component starts in the left partition.
    ///
    /// - Returns: A bipartition if the graph is bipartite, `nil` otherwise
    /// - Complexity: O(V + E)
    @inlinable
    public func bipartition() -> (left: [VertexDescriptor], right: [VertexDescriptor])? {
        var members: [VertexDescriptor] = []
        var position: [VertexDescriptor: Int] = [:]
        for vertex in vertices() where position[vertex] == nil {
            position[vertex] = members.count
            members.append(vertex)
        }

        // The vertex at position `p` has its successors at `successorStart[p] ..< successorStart[p + 1]`.
        // Flat arrays of positions avoid an array and repeated hashing for each vertex.
        var successorPositions: [Int] = []
        var successorStart = [0]
        for vertex in members {
            for successor in successors(of: vertex) {
                guard let target = position[successor] else { return nil }
                successorPositions.append(target)
            }
            successorStart.append(successorPositions.count)
        }

        // The same layout for predecessors, filled by a counting sort on the edge targets.
        var predecessorStart = Array(repeating: 0, count: members.count + 1)
        for target in successorPositions { predecessorStart[target + 1] += 1 }
        for target in members.indices { predecessorStart[target + 1] += predecessorStart[target] }
        var predecessorPositions = Array(repeating: 0, count: successorPositions.count)
        var nextSlot = predecessorStart
        for source in members.indices {
            for target in successorPositions[successorStart[source] ..< successorStart[source + 1]] {
                predecessorPositions[nextSlot[target]] = source
                nextSlot[target] += 1
            }
        }

        var color = [BipartitePartition?](repeating: nil, count: members.count)
        var order: [Int] = []
        order.reserveCapacity(members.count)
        var examined = 0

        // Color each weak component breadth first
        for root in members.indices where color[root] == nil {
            color[root] = .left
            order.append(root)

            while examined < order.count {
                let current = order[examined]
                examined += 1
                let outgoing = successorPositions[successorStart[current] ..< successorStart[current + 1]]
                let incoming = predecessorPositions[predecessorStart[current] ..< predecessorStart[current + 1]]
                for neighbor in chain(outgoing, incoming) {
                    if color[neighbor] == nil {
                        color[neighbor] = color[current]?.opposite
                        order.append(neighbor)
                    } else if color[neighbor] == color[current] {
                        return nil
                    }
                }
            }
        }

        return (
            left: order.filter { color[$0] == .left }.map { members[$0] },
            right: order.filter { color[$0] == .right }.map { members[$0] }
        )
    }
}
