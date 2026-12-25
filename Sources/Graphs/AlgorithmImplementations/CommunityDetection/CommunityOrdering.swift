#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    // Louvain needs the original vertex order for the partition even when the
    // move order is different. OrderingRows shares incidences but forwards vertices().
    @usableFromInline
    struct ListedRows<Base: BidirectionalGraph>: BidirectionalGraph, VertexListGraph {
        @usableFromInline
        typealias VertexDescriptor = Base.VertexDescriptor
        @usableFromInline
        typealias EdgeDescriptor = Base.EdgeDescriptor
        @usableFromInline
        typealias IncomingEdges = Base.IncomingEdges
        @usableFromInline
        typealias OutgoingEdges = Base.OutgoingEdges
        @usableFromInline
        typealias Vertices = [VertexDescriptor]

        @usableFromInline let base: Base
        @usableFromInline let listing: [Base.VertexDescriptor]

        @inlinable
        init(base: Base, listing: [Base.VertexDescriptor]) {
            self.base = base
            self.listing = listing
        }

        @inlinable
        func vertices() -> [Base.VertexDescriptor] { listing }
        @inlinable
        func outgoingEdges(of vertex: Base.VertexDescriptor) -> Base.OutgoingEdges { base.outgoingEdges(of: vertex) }
        @inlinable
        func incomingEdges(of vertex: Base.VertexDescriptor) -> Base.IncomingEdges { base.incomingEdges(of: vertex) }
        @inlinable
        func outDegree(of vertex: Base.VertexDescriptor) -> Int { base.outDegree(of: vertex) }
        @inlinable
        func inDegree(of vertex: Base.VertexDescriptor) -> Int { base.inDegree(of: vertex) }
        @inlinable
        func source(of edge: Base.EdgeDescriptor) -> Base.VertexDescriptor? { base.source(of: edge) }
        @inlinable
        func destination(of edge: Base.EdgeDescriptor) -> Base.VertexDescriptor? { base.destination(of: edge) }
    }

    extension ListedRows: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

    extension ListedRows: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
        @inlinable
        func edgeIdentity(of edge: Base.EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }
        @inlinable
        var exposesBothIncidences: Bool { base.exposesBothIncidences }
    }

    extension IncidenceOrdering {
        @inlinable
        func communityOrder(_ graph: Graph, _ vertices: [Graph.VertexDescriptor]) -> (visits: [Graph.VertexDescriptor], rows: OrderingRows<Graph>?) {
            if !readsIncidences || Graph.self is any StoredIncidences.Type {
                return (orderRows(in: ListedRows(base: graph, listing: vertices), observation: nil), nil)
            }
            let rows = OrderingRows(graph)
            return (orderRows(in: ListedRows(base: rows, listing: vertices), observation: nil), rows)
        }
    }
#endif
