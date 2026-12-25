#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Built-in orderings can run on a view of the same vertices. This lets
    /// sequential coloring retain incidences across both passes without changing
    /// the graph type or event payloads seen by a client's ordering strategy.
    @usableFromInline
    protocol IncidenceOrdering: VertexOrderingAlgorithm {
        var readsIncidences: Bool { get }

        func orderPreparedRows<Rows: IncidenceGraph<Graph.VertexDescriptor, Graph.EdgeDescriptor> & BidirectionalGraph & VertexListGraph>(
            in graph: Rows,
            observation: AlgorithmObservation<Event>?
        ) -> [Graph.VertexDescriptor]
    }

    @usableFromInline
    func hasPairedIncidences(_ graph: some Graph) -> Bool { graph is any PairedIncidenceSource }

    extension IncidenceOrdering {
        @inlinable
        func orderRows<Rows: IncidenceGraph<Graph.VertexDescriptor, Graph.EdgeDescriptor> & BidirectionalGraph & VertexListGraph>(
            in graph: Rows,
            observation: AlgorithmObservation<Event>?
        ) -> [Graph.VertexDescriptor] {
            if readsIncidences, hasPairedIncidences(graph) {
                return orderPreparedRows(in: OrderingRows(graph), observation: observation)
            }
            return orderPreparedRows(in: graph, observation: observation)
        }

        @inlinable var readsIncidences: Bool { true }

        @inlinable
        func orderForColoring(in graph: OrderingRows<Graph>) -> [Graph.VertexDescriptor] {
            orderPreparedRows(in: graph, observation: nil)
        }
    }

    extension SmallestLastVertexOrderingAlgorithm: IncidenceOrdering {}
    extension ReverseCuthillMcKeeOrderingAlgorithm: IncidenceOrdering {}

    extension ObservedAlgorithm: IncidenceOrdering where Base: IncidenceOrdering {
        @inlinable var readsIncidences: Bool { base.readsIncidences }

        @inlinable
        func orderPreparedRows<Rows: IncidenceGraph<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor> & BidirectionalGraph & VertexListGraph>(
            in graph: Rows,
            observation: AlgorithmObservation<Event>?
        ) -> [Base.Graph.VertexDescriptor] {
            withObservation(observation) { base, combined in base.orderPreparedRows(in: graph, observation: combined) }
        }
    }
#endif
