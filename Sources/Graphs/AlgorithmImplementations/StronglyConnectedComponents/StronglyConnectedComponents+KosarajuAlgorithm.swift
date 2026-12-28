#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// Kosaraju's algorithm for finding strongly connected components.
    ///
    /// Kosaraju's algorithm finds strongly connected components in a directed graph
    /// by performing two depth-first searches: first on the original graph to get
    /// finish times, then on the transposed graph in reverse finish time order.
    ///
    /// When the graph supplies only outgoing edges, the first pass indexes each edge
    /// by destination for the second pass. Native incoming rows keep their own order.
    /// On undirected views whose two directions share single-pass inputs, both
    /// searches reuse the same underlying rows, preserving each direction's order.
    ///
    /// - Complexity: O(V + E) time. Indexing incoming edges or retaining shared rows can take O(V + E) extra space.
    public struct Kosaraju<Graph: IncidenceGraph & VertexListGraph>: StronglyConnectedComponentsAlgorithm, Sendable
    where Graph.VertexDescriptor: Hashable {
        /// Creates a new Kosaraju SCC algorithm.
        @inlinable
        public init() {}

        @inlinable
        public func stronglyConnectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> StronglyConnectedComponentsResult<Graph.VertexDescriptor> {
            let kosaraju = KosarajuRun(on: graph)
            return kosaraju.stronglyConnectedComponents(observation: observation)
        }
    }

    extension StronglyConnectedComponentsAlgorithm {
        /// Creates a Kosaraju SCC algorithm.
        ///
        /// - Returns: A new Kosaraju SCC algorithm
        @inlinable
        public static func kosaraju<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == Kosaraju<Graph>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }
#endif
