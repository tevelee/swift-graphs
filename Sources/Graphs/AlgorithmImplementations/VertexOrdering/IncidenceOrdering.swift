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

    // Keep the concrete graph and its degree implementations when both directions are available.
    @usableFromInline
    protocol BidirectionalOrdering: IncidenceOrdering where Graph: BidirectionalGraph {}

    extension SmallestLastVertexOrdering: BidirectionalOrdering where Graph: BidirectionalGraph {}
    extension ReverseCuthillMcKee: BidirectionalOrdering where Graph: BidirectionalGraph {}
    extension SortedVertexOrdering: BidirectionalOrdering where Graph: BidirectionalGraph {}
    extension ObservedAlgorithm: BidirectionalOrdering where Base: BidirectionalOrdering {}

    extension BidirectionalOrdering {
        @inlinable
        func nativeOrder(_ graph: Graph, reusingRows: Bool, _ observation: AlgorithmObservation<Event>?) -> [Graph.VertexDescriptor] {
            if reusingRows && !(Graph.self is any StoredIncidences.Type) {
                return orderRows(in: graph.memoized(), observation: observation)
            }
            return orderRows(in: graph, observation: observation)
        }
    }

    extension IncidenceOrdering {
        @inlinable
        func orderGraph(_ graph: Graph, reusingRows: Bool = false, observation: AlgorithmObservation<Event>?) -> [Graph.VertexDescriptor] {
            // Open the strategy before casting the method for runtimes without constrained existentials.
            typealias Run = (Graph, Bool, AlgorithmObservation<Event>?) -> [Graph.VertexDescriptor]
            func open<Order: BidirectionalOrdering>(_ ordering: Order) -> Run? {
                // Swift 6.0 and 6.1 reject a direct cast between the opened and original associated types.
                (ordering.nativeOrder as Any) as? Run
            }
            if let ordering = self as? any BidirectionalOrdering, let run = open(ordering) {
                return run(graph, reusingRows, observation)
            }
            return orderPreparedRows(in: OrderingRows(graph), observation: observation)
        }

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

    extension SmallestLastVertexOrdering: IncidenceOrdering {}
    extension ReverseCuthillMcKee: IncidenceOrdering {}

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
