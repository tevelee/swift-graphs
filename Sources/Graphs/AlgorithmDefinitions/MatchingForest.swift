// Opaque input edges have no equality test. A matching and its value copies
// share this token so both orientations can be validated without comparing edges.
@usableFromInline
final class MatchingScope: Hashable, Sendable {
    @usableFromInline
    init() {}

    @usableFromInline
    static func == (lhs: MatchingScope, rhs: MatchingScope) -> Bool { lhs === rhs }
    @usableFromInline
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

/// An oriented incidence of a pair. Both directions retain the same original descriptor.
public struct MatchingEdge<Vertex, Edge>: EdgeProtocol {
    /// The vertex where this step begins.
    public let source: Vertex
    /// The partner reached by the step.
    public let destination: Vertex
    /// The selected edge in the input graph, in its original direction.
    public let base: Edge

    fileprivate let index: Int
    fileprivate let scope: MatchingScope?

    fileprivate var reversed: Self { Self(source: destination, destination: source, base: base, index: index, scope: scope) }
}
extension MatchingEdge: Sendable where Vertex: Sendable, Edge: Sendable {}
extension MatchingEdge: Equatable where Vertex: Equatable, Edge: Equatable {}
extension MatchingEdge: Hashable where Vertex: Hashable, Edge: Hashable {}

extension GeneralMatchingResult: Forest, UndirectedIncidenceGraph, BidirectionalGraph, VertexListGraph, EdgeListGraph, EdgeLookupGraph {
    public typealias VertexDescriptor = Vertex
    public typealias EdgeDescriptor = MatchingEdge<Vertex, Edge>

    /// Every vertex, including those without a partner.
    public func vertices() -> Set<Vertex> { matchedVertices.union(unmatchedVertices) }
    /// The number of vertices, including isolates.
    public var vertexCount: Int { positions.count + unmatchedVertices.count }
    private func incidence(at index: Int) -> EdgeDescriptor {
        let link = links[index]
        return MatchingEdge(source: link.source, destination: link.destination, base: matchingEdges[index], index: index, scope: scope)
    }

    /// One incidence per pair in the same order as `matchingEdges`.
    public func edges() -> some Sequence<EdgeDescriptor> { links.indices.lazy.map(incidence) }
    /// The number of pairs.
    public var edgeCount: Int { matchingSize }
    /// The pair's position in `matchingEdges`, shared by both incidences.
    public func edgeIdentity(of edge: EdgeDescriptor) -> Int { edge.index }

    /// The partner link oriented away from this vertex, if matched.
    public func outgoingEdges(of vertex: Vertex) -> [EdgeDescriptor] {
        guard let i = positions[vertex] else { return [] }
        let link = incidence(at: i)
        return [link.source == vertex ? link : link.reversed]
    }

    /// The partner link oriented toward this vertex, if matched.
    public func incomingEdges(of vertex: Vertex) -> [EdgeDescriptor] {
        guard let i = positions[vertex] else { return [] }
        let link = incidence(at: i)
        return [link.destination == vertex ? link : link.reversed]
    }

    /// One for a paired vertex, zero otherwise.
    public func outDegree(of vertex: Vertex) -> Int { positions[vertex] == nil ? 0 : 1 }
    /// One for a paired vertex, zero otherwise.
    public func inDegree(of vertex: Vertex) -> Int { outDegree(of: vertex) }

    private func contains(_ edge: EdgeDescriptor) -> Bool {
        guard positions[edge.source] == edge.index, positions[edge.destination] == edge.index else { return false }
        if let matches { return matches(matchingEdges[edge.index], edge.base) }
        return scope === edge.scope
    }

    /// The start of this incidence, or nil if it belongs to a different selection.
    public func source(of edge: EdgeDescriptor) -> Vertex? { contains(edge) ? edge.source : nil }

    /// The end of this incidence, or nil if it belongs to a different selection.
    public func destination(of edge: EdgeDescriptor) -> Vertex? { contains(edge) ? edge.destination : nil }
}

extension MatchingResult: Forest, UndirectedIncidenceGraph, BidirectionalGraph, VertexListGraph, EdgeListGraph, EdgeLookupGraph {
    public typealias VertexDescriptor = Vertex
    public typealias EdgeDescriptor = MatchingEdge<Vertex, Edge>

    /// All vertices from both partitions, including isolates.
    public func vertices() -> Set<Vertex> { matchedVertices.union(unmatchedVertices) }
    /// The number of vertices across both partitions.
    public var vertexCount: Int { matching.vertexCount }
    /// One left-to-right incidence per pair in the same order as `matchingEdges`.
    public func edges() -> some Sequence<EdgeDescriptor> { matching.edges() }
    /// The number of pairs.
    public var edgeCount: Int { matchingSize }
    /// The pair's position in `matchingEdges`, shared by both incidences.
    public func edgeIdentity(of edge: EdgeDescriptor) -> Int { matching.edgeIdentity(of: edge) }
    /// The partner link oriented away from this vertex, if matched.
    public func outgoingEdges(of vertex: Vertex) -> [EdgeDescriptor] { matching.outgoingEdges(of: vertex) }
    /// The partner link oriented toward this vertex, if matched.
    public func incomingEdges(of vertex: Vertex) -> [EdgeDescriptor] { matching.incomingEdges(of: vertex) }
    /// One for a paired vertex, zero otherwise.
    public func outDegree(of vertex: Vertex) -> Int { matching.outDegree(of: vertex) }
    /// One for a paired vertex, zero otherwise.
    public func inDegree(of vertex: Vertex) -> Int { matching.inDegree(of: vertex) }
    /// The start of this incidence.
    public func source(of edge: EdgeDescriptor) -> Vertex? { matching.source(of: edge) }
    /// The end of this incidence.
    public func destination(of edge: EdgeDescriptor) -> Vertex? { matching.destination(of: edge) }
}
