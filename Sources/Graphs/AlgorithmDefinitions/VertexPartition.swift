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
    public func quotient<Value>(
        by partition: VertexPartition<VertexDescriptor>,
        initialEdgeValue: @autoclosure () -> Value,
        accumulate: (inout Value, EdgeDescriptor) -> Void
    ) -> KeyedGraph<Int, [VertexDescriptor], Value> {
        quotient(by: partition, over: vertices(), outgoing: outgoingEdges, initialEdgeValue: initialEdgeValue, accumulate: accumulate)
    }

    @usableFromInline
    func quotient<Value>(
        by partition: VertexPartition<VertexDescriptor>,
        over vertices: @autoclosure () -> some Sequence<VertexDescriptor>,
        outgoing: (VertexDescriptor) -> some Sequence<EdgeDescriptor>,
        initialEdgeValue: () -> Value,
        accumulate: (inout Value, EdgeDescriptor) -> Void
    ) -> KeyedGraph<Int, [VertexDescriptor], Value> {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return .init() }
        var condensed = KeyedGraph<Int, [VertexDescriptor], Value>(minimumVertexCapacity: partition.groups.count)
        var nonemptyGroups = 0
        for key in partition.groups.indices {
            guard !cancellation.hasRunOut else { return .init() }
            let members = partition.groups[key]
            if !members.isEmpty { nonemptyGroups += 1 }
            condensed[key] = members
        }

        // A crossing needs two nonempty groups. Leave single-pass inputs untouched otherwise.
        guard !cancellation.hasRunOut else { return .init() }
        guard nonemptyGroups > 1 else { return condensed }
        let component = partition.vertexToGroup
        var connections: [Pair<Int, Int>: KeyedEdge<Int>] = [:]
        var roots = vertices().makeIterator()
        while !cancellation.hasRunOut, let vertex = roots.next() {
            guard !cancellation.hasRunOut, let source = component[vertex], !cancellation.hasRunOut else { continue }
            var row = outgoing(vertex).makeIterator()
            while !cancellation.hasRunOut, let edge = row.next() {
                guard !cancellation.hasRunOut, let end = destination(of: edge), !cancellation.hasRunOut,
                    let destination = component[end], source != destination, !cancellation.hasRunOut
                else { continue }
                let endpoints = Pair(source, destination)
                if let connection = connections[endpoints] {
                    condensed.modifyValue(of: connection) { accumulate(&$0, edge) }
                } else {
                    var value = initialEdgeValue()
                    guard !cancellation.hasRunOut else { return .init() }
                    accumulate(&value, edge)
                    guard !cancellation.hasRunOut else { return .init() }
                    connections[endpoints] = condensed.addEdge(from: source, to: destination, value: value)
                }
            }
        }
        return cancellation.hasRunOut ? .init() : condensed
    }
}
