#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MinimumSpanningTreeAlgorithm {
        /// Creates Prim's algorithm for the whole graph.
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == Prim<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == Prim<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable {
            .init(edgeWeight: .value)
        }

        /// Spans just the component containing the start vertex.
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>,
            startVertex: Graph.VertexDescriptor
        ) -> Self where Self == Prim<Graph, Weight>.Component, Graph.VertexDescriptor: Hashable {
            Prim(edgeWeight: weight).startingAt(startVertex)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(startVertex: Graph.VertexDescriptor) -> Self
        where Self == Prim<Graph, Graph.Payload>.Component, Graph.VertexDescriptor: Hashable {
            Prim(edgeWeight: .value).startingAt(startVertex)
        }
    }

    extension Prim: MinimumSpanningForestAlgorithm {}
#endif
