#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Orders vertices stably, emitting each vertex in its final position.
    public struct SortedVertexOrdering<Graph: BidirectionalGraph & VertexListGraph>: VertexOrderingAlgorithm where Graph.VertexDescriptor: Hashable {
        public typealias Event = Graph.VertexDescriptor
        @usableFromInline let precedes: ((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool)?

        @inlinable
        init(precedes: ((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool)?) { self.precedes = precedes }

        /// Returns the ordered vertices. Equivalent vertices retain vertex-list order.
        @inlinable
        public func vertexOrder(in graph: Graph, observation: AlgorithmObservation<Event>?) -> [Graph.VertexDescriptor] {
            orderRows(in: graph, observation: observation)
        }
    }

    extension SortedVertexOrdering: IncidenceOrdering {
        @inlinable var readsIncidences: Bool { precedes == nil }

        @inlinable
        func orderPreparedRows<Rows: IncidenceGraph<Graph.VertexDescriptor, Graph.EdgeDescriptor> & BidirectionalGraph & VertexListGraph>(
            in graph: Rows,
            observation: AlgorithmObservation<Event>?
        ) -> [Graph.VertexDescriptor] {
            let cancellation = GraphCancellation(Graph.self)
            let vertices: [Graph.VertexDescriptor]
            if let precedes {
                vertices = cancellation.sorted(graph.vertices(), by: precedes)
            } else {
                var ranked: [(vertex: Graph.VertexDescriptor, degree: Int)] = []
                guard !cancellation.hasRunOut else { return [] }
                // A symmetry check may itself consume and retain the vertex list.
                let symmetric = (graph as? any UndirectedIncidenceGraph)?.exposesBothIncidences
                guard !cancellation.hasRunOut else { return [] }
                // A vertex can occur in several positions but supply its rows only once.
                var degrees: [Graph.VertexDescriptor: Int] = [:]
                cancellation.forEach(graph.vertices()) { vertex in
                    if let degree = degrees[vertex] {
                        ranked.append((vertex, degree))
                        return
                    }
                    guard !cancellation.hasRunOut else { return }
                    let degree =
                        symmetric.map { graph.degree(of: vertex, isUndirected: $0, cancellation: cancellation) }
                        ?? graph.degree(of: vertex)
                    guard !cancellation.hasRunOut else { return }
                    degrees[vertex] = degree
                    ranked.append((vertex, degree))
                }
                vertices = cancellation.sorted(ranked) { $0.degree > $1.degree }.map(\.vertex)
            }
            if let observation { cancellation.forEach(vertices, observation.receive) }
            return cancellation.hasRunOut ? [] : vertices
        }
    }

    extension VertexOrderingAlgorithm {
        /// Sorts by a strict weak ordering, retaining vertex-list order for ties.
        @inlinable
        public static func sorted<G>(by precedes: @escaping (G.VertexDescriptor, G.VertexDescriptor) -> Bool) -> Self where Self == SortedVertexOrdering<G> {
            Self(precedes: precedes)
        }

        /// Orders vertices by decreasing degree, computing the degree of each vertex once.
        /// Repeated vertices keep all their positions in the stable ordering.
        @inlinable
        public static func largestDegreeFirst<G>() -> Self where Self == SortedVertexOrdering<G> {
            Self(precedes: nil)
        }
    }
#endif
