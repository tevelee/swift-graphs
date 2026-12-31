// Opaque input edges have no equality test. A matching and its value copies
// share this token so both orientations can be validated without comparing edges.
@usableFromInline
final class MatchingScope: Hashable, Sendable {
    @inlinable
    init() {}

    @inlinable
    static func == (lhs: MatchingScope, rhs: MatchingScope) -> Bool { lhs === rhs }
    @inlinable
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

    @usableFromInline let index: Int
    @usableFromInline let scope: MatchingScope?

    @inlinable
    init(source: Vertex, destination: Vertex, base: Edge, index: Int, scope: MatchingScope?) {
        self.source = source
        self.destination = destination
        self.base = base
        self.index = index
        self.scope = scope
    }

    @inlinable
    var reversed: Self { Self(source: destination, destination: source, base: base, index: index, scope: scope) }
}
extension MatchingEdge: Sendable where Vertex: Sendable, Edge: Sendable {}
extension MatchingEdge: Equatable where Vertex: Equatable, Edge: Equatable {}
extension MatchingEdge: Hashable where Vertex: Hashable, Edge: Hashable {}

extension GeneralMatchingResult: Forest, UndirectedIncidenceGraph, BidirectionalGraph, VertexListGraph, EdgeListGraph, EdgeLookupGraph {
    public typealias VertexDescriptor = Vertex
    public typealias EdgeDescriptor = MatchingEdge<Vertex, Edge>

    /// Every vertex, including those without a partner.
    @inlinable
    public func vertices() -> Set<Vertex> { matchedVertices.union(unmatchedVertices) }
    /// The number of vertices, including isolates.
    public var vertexCount: Int { positions.count + unmatchedVertices.count }
    @inlinable
    func incidence(at index: Int) -> EdgeDescriptor {
        let link = links[index]
        return MatchingEdge(source: link.source, destination: link.destination, base: matchingEdges[index], index: index, scope: scope)
    }

    /// One incidence per pair in the same order as `matchingEdges`.
    @inlinable
    public func edges() -> some Sequence<EdgeDescriptor> { links.indices.lazy.map(incidence) }
    /// The number of pairs.
    public var edgeCount: Int { matchingSize }
    /// The pair's position in `matchingEdges`, shared by both incidences.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Int { edge.index }

    /// The partner link oriented away from this vertex, if matched.
    @inlinable
    public func outgoingEdges(of vertex: Vertex) -> [EdgeDescriptor] {
        guard let i = positions[vertex] else { return [] }
        let link = incidence(at: i)
        return [link.source == vertex ? link : link.reversed]
    }

    /// The partner link oriented toward this vertex, if matched.
    @inlinable
    public func incomingEdges(of vertex: Vertex) -> [EdgeDescriptor] {
        guard let i = positions[vertex] else { return [] }
        let link = incidence(at: i)
        return [link.destination == vertex ? link : link.reversed]
    }

    /// One for a paired vertex, zero otherwise.
    @inlinable
    public func outDegree(of vertex: Vertex) -> Int { positions[vertex] == nil ? 0 : 1 }
    /// One for a paired vertex, zero otherwise.
    @inlinable
    public func inDegree(of vertex: Vertex) -> Int { outDegree(of: vertex) }

    /// Whether this vertex is present, including vertices without a partner.
    /// - Complexity: Expected O(1).
    @inlinable
    public func contains(vertex: Vertex) -> Bool { isMatched(vertex) || isUnmatched(vertex) }

    /// Whether this incidence represents a selected pair in either direction.
    /// Checks the pair's position, endpoints and original edge. For edges without
    /// equality, use an incidence from this matching or a copy of it.
    /// - Complexity: Expected O(1).
    @_disfavoredOverload
    @inlinable
    public func contains(edge: EdgeDescriptor) -> Bool {
        guard positions[edge.source] == edge.index, positions[edge.destination] == edge.index else { return false }
        if let matches { return matches(matchingEdges[edge.index], edge.base) }
        return scope === edge.scope
    }

    /// The start of this incidence, or nil if it belongs to a different selection.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> Vertex? { contains(edge: edge) ? edge.source : nil }

    /// The end of this incidence, or nil if it belongs to a different selection.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> Vertex? { contains(edge: edge) ? edge.destination : nil }
}

extension MatchingResult: Forest, UndirectedIncidenceGraph, BidirectionalGraph, VertexListGraph, EdgeListGraph, EdgeLookupGraph {
    public typealias VertexDescriptor = Vertex
    public typealias EdgeDescriptor = MatchingEdge<Vertex, Edge>

    /// All vertices from both partitions, including isolates.
    @inlinable
    public func vertices() -> Set<Vertex> { matchedVertices.union(unmatchedVertices) }
    /// The number of vertices across both partitions.
    public var vertexCount: Int { matching.vertexCount }
    /// One left-to-right incidence per pair in the same order as `matchingEdges`.
    @inlinable
    public func edges() -> some Sequence<EdgeDescriptor> { matching.edges() }
    /// The number of pairs.
    public var edgeCount: Int { matchingSize }
    /// The pair's position in `matchingEdges`, shared by both incidences.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Int { matching.edgeIdentity(of: edge) }
    /// The partner link oriented away from this vertex, if matched.
    @inlinable
    public func outgoingEdges(of vertex: Vertex) -> [EdgeDescriptor] { matching.outgoingEdges(of: vertex) }
    /// The partner link oriented toward this vertex, if matched.
    @inlinable
    public func incomingEdges(of vertex: Vertex) -> [EdgeDescriptor] { matching.incomingEdges(of: vertex) }
    /// One for a paired vertex, zero otherwise.
    @inlinable
    public func outDegree(of vertex: Vertex) -> Int { matching.outDegree(of: vertex) }
    /// One for a paired vertex, zero otherwise.
    @inlinable
    public func inDegree(of vertex: Vertex) -> Int { matching.inDegree(of: vertex) }
    /// Whether this vertex belongs to either partition, including unmatched vertices.
    /// - Complexity: Expected O(1).
    @inlinable
    public func contains(vertex: Vertex) -> Bool { matching.contains(vertex: vertex) }

    /// Whether this incidence represents a selected pair in either direction.
    /// For edges without equality, use an incidence from this matching or a copy of it.
    /// - Complexity: Expected O(1).
    @_disfavoredOverload
    @inlinable
    public func contains(edge: EdgeDescriptor) -> Bool { matching.contains(edge: edge) }

    /// The start of this incidence.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> Vertex? { matching.source(of: edge) }
    /// The end of this incidence.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> Vertex? { matching.destination(of: edge) }
}

extension MatchingResult: BipartiteGraph {
    /// All vertices originally on the left, including those without a partner.
    @inlinable
    public func leftPartition() -> Set<Vertex> {
        matchedLeftVertices.union(unmatchedLeftVertices)
    }

    /// All vertices originally on the right, including those without a partner.
    @inlinable
    public func rightPartition() -> Set<Vertex> {
        matchedRightVertices.union(unmatchedRightVertices)
    }

    /// The original side of a vertex, or nil if it was absent from the input.
    /// - Complexity: Expected O(1).
    @inlinable
    public func partition(of vertex: Vertex) -> BipartitePartition? {
        if matchedLeftVertices.contains(vertex) || unmatchedLeftVertices.contains(vertex) { return .left }
        if matchedRightVertices.contains(vertex) || unmatchedRightVertices.contains(vertex) { return .right }
        return nil
    }
}

extension GeneralMatchingResult: AdjacencyGraph {
    /// The selected partner, or an empty list if there is none.
    @inlinable
    public func adjacentVertices(of vertex: Vertex) -> [Vertex] {
        guard let partner = partner(of: vertex) else { return [] }
        return [partner]
    }
}

extension MatchingResult: AdjacencyGraph {
    /// The selected partner on the opposite side, or an empty list if there is none.
    @inlinable
    public func adjacentVertices(of vertex: Vertex) -> [Vertex] {
        matching.adjacentVertices(of: vertex)
    }
}
