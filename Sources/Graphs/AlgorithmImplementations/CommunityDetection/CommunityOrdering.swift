#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    // Louvain needs the original vertex order for the partition even when the
    // move order is different. OrderingRows shares incidences but forwards vertices().
    private struct ListedRows<Base: BidirectionalGraph>: BidirectionalGraph, VertexListGraph {
        typealias VertexDescriptor = Base.VertexDescriptor
        typealias EdgeDescriptor = Base.EdgeDescriptor
        typealias IncomingEdges = Base.IncomingEdges
        typealias OutgoingEdges = Base.OutgoingEdges
        typealias Vertices = [VertexDescriptor]

        let base: Base
        let listing: [Base.VertexDescriptor]

        func vertices() -> [Base.VertexDescriptor] { listing }
        func outgoingEdges(of vertex: Base.VertexDescriptor) -> Base.OutgoingEdges { base.outgoingEdges(of: vertex) }
        func incomingEdges(of vertex: Base.VertexDescriptor) -> Base.IncomingEdges { base.incomingEdges(of: vertex) }
        func outDegree(of vertex: Base.VertexDescriptor) -> Int { base.outDegree(of: vertex) }
        func inDegree(of vertex: Base.VertexDescriptor) -> Int { base.inDegree(of: vertex) }
        func source(of edge: Base.EdgeDescriptor) -> Base.VertexDescriptor? { base.source(of: edge) }
        func destination(of edge: Base.EdgeDescriptor) -> Base.VertexDescriptor? { base.destination(of: edge) }
    }

    extension ListedRows: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

    extension ListedRows: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
        func edgeIdentity(of edge: Base.EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }
        var exposesBothIncidences: Bool { base.exposesBothIncidences }
    }

    extension IncidenceOrdering {
        func communityOrder(_ graph: Graph, _ vertices: [Graph.VertexDescriptor]) -> (visits: [Graph.VertexDescriptor], rows: OrderingRows<Graph>?) {
            if !readsIncidences || Graph.self is any StoredIncidences.Type {
                return (orderRows(in: ListedRows(base: graph, listing: vertices), observation: nil), nil)
            }
            let rows = OrderingRows(graph)
            return (orderRows(in: ListedRows(base: rows, listing: vertices), observation: nil), rows)
        }
    }
#endif
