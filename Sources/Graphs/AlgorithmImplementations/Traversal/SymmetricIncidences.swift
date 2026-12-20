/// A symmetric row already includes every neighbor. Carry the original
/// descriptor for observers alongside the resolved endpoints.
@usableFromInline
struct SymmetricIncidences<Base: IncidenceGraph>: IncidenceGraph {
    @usableFromInline typealias VertexDescriptor = Base.VertexDescriptor
    @usableFromInline typealias EdgeDescriptor = (source: VertexDescriptor, destination: VertexDescriptor, edge: Base.EdgeDescriptor)

    @usableFromInline let base: Base

    @inlinable init(_ graph: Base) { base = graph }

    @inlinable func outgoingEdges(of vertex: VertexDescriptor) -> some Sequence<EdgeDescriptor> {
        base.outgoingEdges(of: vertex).lazy.compactMap { edge in
            base.destination(of: edge).map { (source: vertex, destination: $0, edge: edge) }
        }
    }

    @inlinable func source(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.source }
    @inlinable func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.destination }

    @inlinable func outDegree(of vertex: VertexDescriptor) -> Int {
        base.outDegree(of: vertex)
    }
}
