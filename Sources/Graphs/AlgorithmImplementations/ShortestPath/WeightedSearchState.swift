#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// The two iterators publish distinct public event types at the same transitions.
    @usableFromInline
    protocol WeightedSearchEvent {
        associatedtype Vertex
        associatedtype Edge
        associatedtype Weight

        static func vertexExamined(_ vertex: Vertex) -> Self
        static func edgeExamined(_ edge: Edge) -> Self
        static func edgeRelaxed(_ relaxation: EdgeRelaxation<Edge, Weight>) -> Self
        static func edgeNotRelaxed(_ edge: Edge) -> Self
        static func vertexFinished(_ vertex: Vertex) -> Self
    }

    /// The queue and relaxation state for a single lazy, nonnegative-weight search.
    @usableFromInline
    struct WeightedSearchState<G: IncidenceGraph, EdgeWeight: NonnegativeWeight>
    where G.VertexDescriptor: Hashable {
        @usableFromInline typealias Weight = EdgeWeight.Distance

        @usableFromInline let graph: G
        @usableFromInline let source: G.VertexDescriptor
        @usableFromInline let weight: CostDefinition<G, EdgeWeight>
        @usableFromInline var queue = PriorityQueue<Dijkstra<G, EdgeWeight>.PriorityItem>()
        @usableFromInline var settled = Set<G.VertexDescriptor>()
        @usableFromInline var labels = WeightedSearchLabels<G.VertexDescriptor, G.EdgeDescriptor, Weight>()

        @inlinable
        init(graph: G, source: G.VertexDescriptor, weight: CostDefinition<G, EdgeWeight>, initialDistance: Weight = .zero) {
            self.graph = graph
            self.source = source
            self.weight = weight
            labels.record(initialDistance, at: source)
            queue.enqueue(.init(vertex: source, cost: .finite(initialDistance)))
        }

        @inlinable
        mutating func next<Event: WeightedSearchEvent>(
            skippingSettledDestinations: Bool,
            observation: AlgorithmObservation<Event>?
        ) -> G.VertexDescriptor?
        where Event.Vertex == G.VertexDescriptor, Event.Edge == G.EdgeDescriptor, Event.Weight == Weight {
            while let item = queue.dequeue() {
                guard !settled.contains(item.vertex) else { continue }
                if skippingSettledDestinations && item.cost != labels.distance(to: item.vertex) { continue }

                observation?.receive(.vertexExamined(item.vertex))
                for edge in graph.outgoingEdges(of: item.vertex) {
                    observation?.receive(.edgeExamined(edge))
                    guard let next = graph.destination(of: edge) else { continue }
                    if skippingSettledDestinations && settled.contains(next) { continue }

                    let cost = item.cost + weight.costToExplore(edge, graph).distance
                    if cost < labels.distance(to: next), case .finite(let value) = cost {
                        labels.record(value, at: next, via: edge)
                        queue.enqueue(.init(vertex: next, cost: cost))
                        observation?.receive(.edgeRelaxed(.init(edge: edge, newCost: value)))
                    } else {
                        observation?.receive(.edgeNotRelaxed(edge))
                    }
                }
                settled.insert(item.vertex)
                observation?.receive(.vertexFinished(item.vertex))
                return item.vertex
            }
            return nil
        }
    }
#endif
