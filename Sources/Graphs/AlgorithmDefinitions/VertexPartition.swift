/// Ordered groups and a reverse index for constant-time membership queries.
public struct VertexPartition<Vertex: Hashable> {
    /// Members in the order supplied, including empty groups.
    public let groups: [[Vertex]]
    /// Maps each vertex to its group index.
    public let vertexToGroup: [Vertex: Int]

    /// Builds the index once. Supply disjoint groups. For repeated vertices the last assignment wins.
    public init(groups: [[Vertex]]) {
        self.groups = groups
        // Iterating the outer indices avoids temporary allocations for
        // each nested array when the vertex type is generic.
        let count = groups.indices.reduce(0) { $0 + groups[$1].count }
        var indices = [Vertex: Int](minimumCapacity: count)
        for index in groups.indices {
            for vertex in groups[index] { indices[vertex] = index }
        }
        vertexToGroup = indices
    }
    /// Returns nil for an unassigned vertex.
    public func groupIndex(for vertex: Vertex) -> Int? { vertexToGroup[vertex] }

    /// Returns the members of the vertex's group, in their original order.
    public func group(containing vertex: Vertex) -> [Vertex]? {
        vertexToGroup[vertex].map { groups[$0] }
    }

    /// Returns true only if both vertices belong to the same group.
    public func areInSameGroup(_ first: Vertex, _ second: Vertex) -> Bool {
        guard let index = vertexToGroup[first] else { return false }
        return index == vertexToGroup[second]
    }
}
extension VertexPartition: Sendable where Vertex: Sendable {}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Collapses each group to its index and groups all original crossing edges by ordered pair.
    /// Edges within a group or touching unassigned vertices are omitted. Empty groups stay isolated.
    /// Unlike strong component condensation, a quotient may contain cycles.
    @inlinable
    public func quotient(by partition: VertexPartition<VertexDescriptor>) -> KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]> {
        quotient(by: partition, initialEdgeValue: []) { $0.append($1) }
    }

    /// Reduces crossing edges in incidence order, separately for each ordered pair of groups.
    /// The initial value is evaluated once per pair. Internal and unassigned edges are omitted.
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
        var roots = vertices().makeIterator()
        while !cancellation.hasRunOut, let vertex = roots.next() {
            guard !cancellation.hasRunOut, let source = component[vertex], !cancellation.hasRunOut else { continue }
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
    // Only the input scan needs to specialize to the client's graph and iterators.
    @usableFromInline
    struct QuotientBuilder<Value> {
        @usableFromInline var condensed: KeyedGraph<Int, [Vertex], Value>
        @usableFromInline let hasPossibleCrossings: Bool
        private var connections: [Pair<Int, Int>: KeyedEdge<Int>] = [:]
        private let cancellation: GraphCancellation

        @usableFromInline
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

        @usableFromInline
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
                    condensed.modifyValue(of: connection) { accumulate(&$0, edge) }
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
