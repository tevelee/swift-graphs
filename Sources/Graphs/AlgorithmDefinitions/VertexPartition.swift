/// Ordered groups and a reverse index for constant-time membership queries.
public struct VertexPartition<Vertex: Hashable> {
    /// Members in the order supplied, including empty groups.
    public let groups: [[Vertex]]
    /// Maps each vertex to its group index.
    public let vertexToGroup: [Vertex: Int]

    /// Builds the index once. Supply disjoint groups. For repeated vertices the last assignment wins.
    public init(groups: [[Vertex]]) {
        self.groups = groups
        var indices = [Vertex: Int](minimumCapacity: groups.reduce(0) { $0 + $1.count })
        for (index, group) in groups.enumerated() {
            for vertex in group { indices[vertex] = index }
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
        var condensed = KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]>()
        let component = partition.vertexToGroup
        for (key, members) in partition.groups.enumerated() {
            condensed[key] = members
        }

        var connections: [Pair<Int, Int>: KeyedEdge<Int>] = [:]
        for vertex in vertices() {
            for edge in outgoingEdges(of: vertex) {
                guard let source = component[vertex], let destination = destination(of: edge).flatMap({ component[$0] }),
                    source != destination
                else { continue }
                let endpoints = Pair(source, destination)
                if let connection = connections[endpoints] {
                    condensed[connection].append(edge)
                } else {
                    connections[endpoints] = condensed.addEdge(from: source, to: destination, value: [edge])
                }
            }
        }
        return condensed
    }
}
