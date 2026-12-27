/// Selects which edges a traversal collects from a weighted search.
public enum TraversalEdges: Sendable {
    /// Every examined edge, including rejected candidates.
    case examined
    /// Every edge that improved a distance, even if a later path improves it again.
    case relaxed
}

/// Collects examined vertices and selected edges in event order, including repeated examinations.
public struct SearchTraversal<Base: SearchAlgorithm>: TraversalAlgorithm
where Base.Event: VertexExaminedEvent, Base.Event.ExaminedVertex == Base.Graph.VertexDescriptor {
    /// The graph searched by the underlying strategy.
    public typealias Graph = Base.Graph
    /// The original search events.
    public typealias Event = Base.Event
    @usableFromInline let base: Base
    @usableFromInline let edge: (Event) -> Graph.EdgeDescriptor?

    @inlinable
    init(base: Base, edge: @escaping (Event) -> Graph.EdgeDescriptor?) {
        self.base = base
        self.edge = edge
    }

    /// Exhausts a fresh search, forwarding every event to the observer.
    @inlinable
    public func traverse(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        var vertices: [Graph.VertexDescriptor] = []
        var edges: [Graph.EdgeDescriptor] = []
        let collector = AlgorithmObservation<Event> { event in
            if let vertex = Event.examinedVertex(from: event) { vertices.append(vertex) }
            if let selected = edge(event) { edges.append(selected) }
            observation?.receive(event)
        }
        for _ in base.search(from: source, in: graph, observation: collector) {}
        return TraversalResult(vertices: vertices, edges: edges)
    }
}

extension SearchTraversal: StreamingRowStrategy where Base: StreamingRowStrategy {
    func sharingIncidences() -> Self {
        .init(base: base.sharingIncidences(), edge: edge)
    }
}

extension SearchAlgorithm
where
    Event: VertexExaminedEvent & EdgeExaminedEvent,
    Event.ExaminedVertex == Graph.VertexDescriptor, Event.ExaminedEdge == Graph.EdgeDescriptor
{
    /// Collects every examined vertex and edge.
    @inlinable
    public func traversal() -> SearchTraversal<Self> {
        SearchTraversal(base: self, edge: Event.examinedEdge)
    }

    /// Collects examined vertices and either examined or successfully relaxed edges.
    @inlinable
    public func traversal<Weight>(edges: TraversalEdges) -> SearchTraversal<Self>
    where Event: EdgeRelaxedEvent, Event.Relaxation == EdgeRelaxation<Graph.EdgeDescriptor, Weight> {
        switch edges {
            case .examined: return traversal()
            case .relaxed: return SearchTraversal(base: self) { Event.relaxation(from: $0)?.edge }
        }
    }
}
