#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MinimumCutAlgorithm where Weight: Numeric {
        /// Creates a Stoer-Wagner minimum cut algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights
        /// - Returns: A new Stoer-Wagner minimum cut algorithm
        @inlinable
        public static func stoerWagner<Graph: EdgeListGraph & IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == StoerWagner<Graph, Weight>, Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
            .init(edgeWeight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func stoerWagner<Graph: EdgeListGraph & IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == StoerWagner<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
            .init(edgeWeight: .value)
        }
    }

    extension StoerWagner: MinimumCutAlgorithm {
        @inlinable
        public func minimumCut(in graph: Graph, observation: AlgorithmObservation<Event>?) -> MinimumCutResult<Vertex, Edge, Weight>? {
            minimumCut(on: graph, observation: observation)
        }
    }
#endif
