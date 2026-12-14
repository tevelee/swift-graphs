import Algorithms

/// An outgoing-only graph can still be traversed in both directions. Keep the
/// original descriptor for observers even when following an edge backward.
@usableFromInline
struct WeakIncidenceGraph<Base: IncidenceGraph & VertexListGraph>: IncidenceGraph where Base.VertexDescriptor: Hashable {
    @usableFromInline typealias VertexDescriptor = Base.VertexDescriptor
    @usableFromInline typealias EdgeDescriptor = (source: VertexDescriptor, destination: VertexDescriptor, edge: Base.EdgeDescriptor)

    @usableFromInline let base: Base
    @usableFromInline let incoming: [VertexDescriptor: [(edge: Base.EdgeDescriptor, neighbor: VertexDescriptor)]]

    @inlinable init(_ graph: Base) {
        base = graph
        incoming = graph.incomingIncidencesForWeakTraversal()
    }

    @inlinable init(_ graph: Base, directedVertices: [VertexDescriptor]) {
        base = graph
        incoming = graph.incomingIncidencesForWeakTraversal(over: directedVertices)
    }

    @inlinable func outgoingEdges(of vertex: VertexDescriptor) -> some Sequence<EdgeDescriptor> {
        let forward = base.outgoingEdges(of: vertex).lazy.compactMap { edge in
            base.destination(of: edge).map { (source: vertex, destination: $0, edge: edge) }
        }
        let backward = incoming[vertex, default: []].lazy.map { (source: vertex, destination: $0.neighbor, edge: $0.edge) }
        return chain(forward, backward)
    }

    @inlinable func source(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.source }
    @inlinable func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.destination }

    @inlinable func outDegree(of vertex: VertexDescriptor) -> Int {
        base.outDegree(of: vertex) + incoming[vertex, default: []].count
    }
}
