#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MinimumSpanningTreeAlgorithm where Weight: AdditiveArithmetic {
        /// Creates a Prim MST algorithm.
        ///
        /// - Parameters:
        ///   - weight: The cost definition for edge weights
        ///   - startVertex: An explicit root limits coverage to its component. Omit it to span every component.
        /// - Returns: A new Prim MST algorithm
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>,
            startVertex: Graph.VertexDescriptor? = nil
        ) -> Self where Self == Prim<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(edgeWeight: weight, startVertex: startVertex)
        }
    }

    extension Prim: MinimumSpanningTreeAlgorithm {
        @inlinable
        public func minimumSpanningTree(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MinimumSpanningTree<Vertex, Edge, Weight> {
            minimumSpanningTree(on: graph, observation: observation)
        }
    }
#endif
