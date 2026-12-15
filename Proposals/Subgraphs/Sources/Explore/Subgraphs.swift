import Graphs

// For valid descriptors, even when the base has no vertex list.
// Enumerate in caller order, once per vertex, and keep every internal incidence.
struct InducedSubgraph<Base: IncidenceGraph>: IncidenceGraph, VertexListGraph where Base.VertexDescriptor: Hashable {
    typealias VertexDescriptor = Base.VertexDescriptor
    typealias EdgeDescriptor = Base.EdgeDescriptor
    let view: FilteredGraphView<Base>
    let selected: [VertexDescriptor]
    var vertexCount: Int { selected.count }
    func vertices() -> [VertexDescriptor] { selected }
    func outgoingEdges(of v: VertexDescriptor) -> FilteredGraphView<Base>.OutgoingEdges { view.outgoingEdges(of: v) }
    func outDegree(of v: VertexDescriptor) -> Int { view.outDegree(of: v) }
    func source(of edge: EdgeDescriptor) -> VertexDescriptor? { view.source(of: edge) }
    func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { view.destination(of: edge) }
}
extension InducedSubgraph: BidirectionalGraph where Base: BidirectionalGraph {
    func incomingEdges(of v: VertexDescriptor) -> some Sequence<EdgeDescriptor> { view.incomingEdges(of: v) }
    func inDegree(of v: VertexDescriptor) -> Int { view.inDegree(of: v) }
}
extension IncidenceGraph where VertexDescriptor: Hashable {
    func induced(by vertices: some Sequence<VertexDescriptor>) -> InducedSubgraph<Self> {
        var seen = Set<VertexDescriptor>()
        let selected = vertices.filter { seen.insert($0).inserted }
        return InducedSubgraph(view: filterVertices(where: seen.contains), selected: selected)
    }
}
extension UndirectedIncidenceGraph {
    func retainingEdges(_ edges: some Sequence<EdgeDescriptor>) -> FilteredGraphView<Self> {
        precondition(exposesBothIncidences)
        let selected = Set(edges.map(edgeIdentity))
        return filterEdges { selected.contains(edgeIdentity(of: $0)) }
    }
}
extension InducedSubgraph: EdgeListGraph where Base: EdgeListGraph {
    func edges() -> FilteredGraphView<Base>.Edges { view.edges() }
    var edgeCount: Int { view.edgeCount }
}
extension InducedSubgraph: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { view.edgeIdentity(of: edge) }
    var exposesBothIncidences: Bool { view.exposesBothIncidences }
}
extension InducedSubgraph: EdgeValuedGraph where Base: EdgeValuedGraph {
    subscript(edge: EdgeDescriptor) -> Base.Payload { view.base[edge] }
}

extension UndirectedIncidenceGraph where VertexDescriptor: Hashable {
    // Capture the input once. The endpoint order comes from the supplied incidences.
    func induced(byEdges edges: some Sequence<EdgeDescriptor>) -> InducedSubgraph<FilteredGraphView<Self>> {
        let selection = Array(edges)
        let endpoints = selection.flatMap { edge -> [VertexDescriptor] in
            guard let u = source(of: edge), let v = destination(of: edge) else { preconditionFailure("Expected a visible edge") }
            return [u, v]
        }
        return retainingEdges(selection).induced(by: endpoints)
    }
}

extension InducedSubgraph: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

extension InducedSubgraph: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    var topologicalOrder: LazyFilterSequence<Base.TopologicalOrder> { view.topologicalOrder }
}

extension InducedSubgraph {
    // These are base descriptors. Their destinations lie outside this view.
    func edgesLeaving() -> [EdgeDescriptor] {
        selected.flatMap { u in
            view.base.outgoingEdges(of: u).filter { edge in
                guard let v = view.base.destination(of: edge) else { return false }
                return !view.includeVertex(v)
            }
        }
    }
}
