/// Ordered groups and a reverse index for constant-time membership queries.
public struct VertexPartition<Vertex: Hashable> {
    /// Members in the order of their last occurrences, including empty groups.
    public let groups: [[Vertex]]
    /// Maps each vertex to its group index.
    public let vertexToGroup: [Vertex: Int]

    /// Builds the index once. Only the last occurrence of a repeated vertex remains.
    /// Empty groups keep their positions so that group numbers stay stable.
    /// - Complexity: Expected O(G + V) for G groups and V input entries.
    @inlinable
    public init(groups: [[Vertex]]) {
        self.init(groups: groups, cancellation: GraphCancellation(enabled: false))
    }

    @inlinable
    init(groups: [[Vertex]], cancellation: GraphCancellation) {
        // Iterating the outer indices avoids temporary allocations for
        // each nested array when the vertex type is generic.
        var count = 0
        for index in groups.indices {
            if cancellation.hasRunOut { break }
            count += groups[index].count
        }
        var indices = [Vertex: Int](minimumCapacity: cancellation.hasRunOut ? 0 : count)
        indexing: for index in groups.indices {
            for vertex in groups[index] {
                if cancellation.hasRunOut { break indexing }
                indices[vertex] = index
            }
        }
        // Hashing even the final vertex can cancel the task.
        guard !cancellation.hasRunOut else {
            self.groups = []
            vertexToGroup = [:]
            return
        }
        // Disjoint inputs share the original arrays. Only duplicates need a second pass.
        if indices.count == count {
            self.groups = groups
        } else {
            var unique = [[Vertex]](repeating: [], count: groups.count)
            var seen: Set<Vertex> = []
            for index in groups.indices.reversed() {
                guard !cancellation.hasRunOut else { break }
                for vertex in groups[index].reversed() {
                    guard !cancellation.hasRunOut else { break }
                    if seen.insert(vertex).inserted { unique[index].append(vertex) }
                }
                unique[index].reverse()
            }
            guard !cancellation.hasRunOut else {
                self.groups = []
                vertexToGroup = [:]
                return
            }
            self.groups = unique
        }
        vertexToGroup = indices
    }

    /// Membership labels are positions in the original vertex list. Assign
    /// compact group numbers on first encounter, preserving both orders.
    @inlinable
    init?(vertices: [Vertex], membership: [Int], cancellation: GraphCancellation) {
        var groupForLabel = [Int?](repeating: nil, count: vertices.count)
        var groups: [[Vertex]] = []
        var indices = [Vertex: Int](minimumCapacity: vertices.count)
        for i in vertices.indices {
            guard !cancellation.hasRunOut else { return nil }
            let label = membership[i]
            let group = groupForLabel[label] ?? groups.count
            if group == groups.count {
                groupForLabel[label] = group
                groups.append([])
            }
            groups[group].append(vertices[i])
            indices[vertices[i]] = group
        }
        guard !cancellation.hasRunOut else { return nil }
        self.groups = groups
        vertexToGroup = indices
    }

    /// Returns nil for an unassigned vertex.
    @inlinable
    public func groupIndex(for vertex: Vertex) -> Int? { vertexToGroup[vertex] }

    /// Returns the members of the vertex's group, in their original order.
    @inlinable
    public func group(containing vertex: Vertex) -> [Vertex]? {
        vertexToGroup[vertex].map { groups[$0] }
    }

    /// Returns true only if both vertices belong to the same group.
    @inlinable
    public func areInSameGroup(_ first: Vertex, _ second: Vertex) -> Bool {
        guard let index = vertexToGroup[first] else { return false }
        return index == vertexToGroup[second]
    }
}

extension VertexPartition: Sendable where Vertex: Sendable {}

extension VertexPartition: PropertyMap {
    /// The group index for this vertex, or `nil` for an unassigned vertex.
    /// - Complexity: Expected O(1).
    @inlinable
    public subscript(vertex: Vertex) -> Int? { groupIndex(for: vertex) }
}

extension VertexPartition: Hashable {
    /// Equal partitions assign each vertex to the same group index and have the same
    /// number of groups. Empty groups count. Member order within a group is ignored.
    @inlinable
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.groups.count == rhs.groups.count && lhs.vertexToGroup == rhs.vertexToGroup
    }

    /// Hashes the group count and the assignment of each vertex.
    @inlinable
    public func hash(into hasher: inout Hasher) {
        hasher.combine(groups.count)
        hasher.combine(vertexToGroup)
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Collapses each group to its index and groups all original crossing edges by ordered pair.
    /// Edges within a group or touching unassigned vertices are omitted. Empty groups stay isolated.
    /// Each distinct source contributes its outgoing row once in first-encounter order,
    /// including every occurrence of a parallel edge. A quotient may contain cycles.
    /// Stops reading the vertex list once every vertex in the partition has supplied its row.
    @inlinable
    public func quotient(by partition: VertexPartition<VertexDescriptor>) -> KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]> {
        quotient(by: partition, initialEdgeValue: []) { $0.append($1) }
    }

    /// Reduces crossing edges in incidence order, separately for each ordered pair of groups.
    /// The initial value is evaluated once per pair. Internal and unassigned edges are omitted.
    /// Each distinct source contributes its outgoing row once, including parallel edges.
    /// Stops reading the vertex list once every vertex in the partition has supplied its row.
    @inlinable
    public func quotient<Value>(
        by partition: VertexPartition<VertexDescriptor>,
        initialEdgeValue: @autoclosure () -> Value,
        accumulate: (inout Value, EdgeDescriptor) -> Void
    ) -> KeyedGraph<Int, [VertexDescriptor], Value> {
        quotient(by: partition, over: vertices(), outgoing: outgoingEdges, initialEdgeValue: initialEdgeValue, accumulate: accumulate)
    }

    @inlinable
    func quotient<Value>(
        by partition: VertexPartition<VertexDescriptor>,
        over vertices: @autoclosure () -> some Sequence<VertexDescriptor>,
        outgoing: (VertexDescriptor) -> some Sequence<EdgeDescriptor>,
        initialEdgeValue: () -> Value,
        accumulate: (inout Value, EdgeDescriptor) -> Void
    ) -> KeyedGraph<Int, [VertexDescriptor], Value> {
        let cancellation = GraphCancellation(Self.self)
        guard var builder = VertexPartition<VertexDescriptor>.QuotientBuilder<Value>(partition, cancellation: cancellation) else { return .init() }
        guard builder.hasPossibleCrossings else { return builder.condensed }
        let component = partition.vertexToGroup
        var visited = Set<VertexDescriptor>(minimumCapacity: component.count)
        var roots = vertices().makeIterator()
        while visited.count < component.count, !cancellation.hasRunOut, let vertex = roots.next() {
            guard !cancellation.hasRunOut, let source = component[vertex], !cancellation.hasRunOut else { continue }
            guard visited.insert(vertex).inserted, !cancellation.hasRunOut else { continue }
            var row = outgoing(vertex).makeIterator()
            while !cancellation.hasRunOut, let edge = row.next() {
                guard !cancellation.hasRunOut, let end = destination(of: edge), !cancellation.hasRunOut,
                    let destination = component[end], source != destination
                else { continue }
                builder.append(edge, from: source, to: destination, initialEdgeValue: initialEdgeValue, accumulate: accumulate)
            }
        }
        return cancellation.hasRunOut ? .init() : builder.condensed
    }
}

extension VertexPartition {
    @usableFromInline
    struct QuotientBuilder<Value> {
        @usableFromInline var condensed: KeyedGraph<Int, [Vertex], Value>
        @usableFromInline let hasPossibleCrossings: Bool
        @usableFromInline var connections: [Pair<Int, Int>: KeyedEdge<Int>] = [:]
        @usableFromInline let cancellation: GraphCancellation

        @inlinable
        init?(_ partition: VertexPartition, cancellation: GraphCancellation) {
            guard !cancellation.hasRunOut else { return nil }
            var nonemptyGroups = 0
            self.cancellation = cancellation
            condensed = .init(minimumVertexCapacity: partition.groups.count)
            for key in partition.groups.indices {
                guard !cancellation.hasRunOut else { return nil }
                let members = partition.groups[key]
                if !members.isEmpty { nonemptyGroups += 1 }
                condensed[key] = members
            }
            guard !cancellation.hasRunOut else { return nil }
            hasPossibleCrossings = nonemptyGroups > 1
        }

        @inlinable
        mutating func append<Edge>(
            _ edge: Edge,
            from source: Int,
            to destination: Int,
            initialEdgeValue: () -> Value,
            accumulate: (inout Value, Edge) -> Void
        ) {
            if !cancellation.hasRunOut {
                let endpoints = Pair(source, destination)
                if let connection = connections[endpoints] {
                    accumulate(&condensed[connection], edge)
                } else {
                    var value = initialEdgeValue()
                    guard !cancellation.hasRunOut else { return }
                    accumulate(&value, edge)
                    guard !cancellation.hasRunOut else { return }
                    connections[endpoints] = condensed.addEdge(from: source, to: destination, value: value)
                }
            }
        }
    }
}
