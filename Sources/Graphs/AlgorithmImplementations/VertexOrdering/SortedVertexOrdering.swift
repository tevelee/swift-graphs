#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Orders vertices stably, emitting each vertex in its final position.
    public struct SortedVertexOrdering<Graph: BidirectionalGraph & VertexListGraph>: VertexOrderingAlgorithm where Graph.VertexDescriptor: Hashable {
        public typealias Event = Graph.VertexDescriptor
        let sorted: (Graph) -> [Graph.VertexDescriptor]

        /// Returns the ordered vertices. Equivalent vertices retain vertex-list order.
        public func orderVertices(in graph: Graph, observation: AlgorithmObservation<Event>?) -> [Graph.VertexDescriptor] {
            let cancellation = GraphCancellation(Graph.self)
            let vertices = sorted(graph)
            if let observation { cancellation.forEach(vertices, observation.receive) }
            return cancellation.hasRunOut ? [] : vertices
        }
    }

    extension VertexOrderingAlgorithm {
        /// Sorts by a strict weak ordering, retaining vertex-list order for ties.
        public static func sorted<G>(by precedes: @escaping (G.VertexDescriptor, G.VertexDescriptor) -> Bool) -> Self where Self == SortedVertexOrdering<G> {
            Self { GraphCancellation(G.self).sorted($0.vertices(), by: precedes) }
        }

        /// Orders vertices by decreasing degree, computing the degree of each vertex once.
        public static func largestDegreeFirst<G>() -> Self where Self == SortedVertexOrdering<G> {
            Self { graph in
                let cancellation = GraphCancellation(G.self)
                var ranked: [(vertex: G.VertexDescriptor, degree: Int)] = []
                cancellation.forEach(graph.vertices()) { ranked.append(($0, graph.degree(of: $0))) }
                return cancellation.sorted(ranked) { $0.degree > $1.degree }.map(\.vertex)
            }
        }
    }
#endif
