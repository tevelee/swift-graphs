#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MinimumSpanningTreeAlgorithm {
        /// Creates Prim's algorithm for the whole graph.
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == Prim<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }

        /// Spans just the component containing the start vertex.
        public static func prim<Graph: IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>,
            startVertex: Graph.VertexDescriptor
        ) -> Self where Self == Prim<Graph, Weight>.Component, Graph.VertexDescriptor: Hashable {
            Prim(edgeWeight: weight).startingAt(startVertex)
        }
    }

    extension Prim: MinimumSpanningForestAlgorithm {}
#endif
