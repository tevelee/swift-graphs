#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Orders vertices stably, emitting each vertex in its final position.
    public struct SortedVertexOrdering<Graph: BidirectionalGraph & VertexListGraph>: VertexOrderingAlgorithm where Graph.VertexDescriptor: Hashable {
        public typealias Event = Graph.VertexDescriptor
        let sorted: (Graph) -> [Graph.VertexDescriptor]

        /// Returns the ordered vertices. Equivalent vertices retain vertex-list order.
        public func orderVertices(in graph: Graph, observation: AlgorithmObservation<Event>?) -> [Graph.VertexDescriptor] {
            let vertices = sorted(graph)
            if let observation { vertices.forEach(observation.receive) }
            return vertices
        }
    }

    extension VertexOrderingAlgorithm {
        /// Sorts by a strict weak ordering, retaining vertex-list order for ties.
        public static func sorted<G>(by precedes: @escaping (G.VertexDescriptor, G.VertexDescriptor) -> Bool) -> Self where Self == SortedVertexOrdering<G> {
            Self { $0.vertices().sorted(by: precedes) }
        }

        /// Orders vertices by decreasing degree, computing the degree of each vertex once.
        public static func largestDegreeFirst<G>() -> Self where Self == SortedVertexOrdering<G> {
            Self { graph in
                graph.vertices().map { (vertex: $0, degree: graph.degree(of: $0)) }
                    .sorted { $0.degree > $1.degree }
                    .map(\.vertex)
            }
        }
    }
#endif
