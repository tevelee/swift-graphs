#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension IncidenceOrdering {
        // Louvain has already read the vertices in partition order. Reuse that
        // listing for the move order and keep any rows it reads for the move pass.
        @inlinable
        func communityOrder(_ graph: Graph, _ vertices: [Graph.VertexDescriptor]) -> (visits: [Graph.VertexDescriptor], rows: OrderingRows<Graph>?) {
            let rows = OrderingRows(graph, listing: vertices)
            let visits = orderPreparedRows(in: rows, observation: nil)
            return (visits, readsIncidences ? rows : nil)
        }
    }
#endif
