#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// Tarjan's algorithm for finding articulation points and bridges.
    ///
    /// Uses a single depth-first search tracking discovery times and low-link values
    /// to identify cut vertices and bridge edges in linear time.
    ///
    /// On a directed graph, reciprocal arcs are paired one for one, and unmatched
    /// arcs can be traversed from either endpoint. Use an undirected view to treat
    /// every stored arc as a distinct undirected edge.
    ///
    /// - Complexity: O(V + E) where V is the number of vertices and E is the number of edges
    public struct TarjanArticulationPointsAlgorithm<Graph: IncidenceGraph & VertexListGraph>: ArticulationPointsAlgorithm
    where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
        /// Creates a new Tarjan articulation points algorithm.
        @inlinable
        public init() {}

        @inlinable
        public func articulationPoints(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> ArticulationPointsResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
            let tarjan = TarjanArticulationPointsRun(on: graph)
            return tarjan.articulationPoints(observation: observation)
        }
    }

    extension ArticulationPointsAlgorithm {
        /// Creates a Tarjan articulation points algorithm.
        ///
        /// - Returns: A new Tarjan articulation points algorithm
        @inlinable
        public static func tarjan<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == TarjanArticulationPointsAlgorithm<Graph>, Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
            .init()
        }
    }
#endif
