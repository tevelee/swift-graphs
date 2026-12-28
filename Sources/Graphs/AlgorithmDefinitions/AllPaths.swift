/// A protocol for algorithms that find all paths between two vertices.
public protocol AllPathsAlgorithm<Graph> {
    /// The type of graph this algorithm operates on.
    associatedtype Graph: IncidenceGraph

    /// The type of sequence returned by the algorithm.
    associatedtype PathSequence: Sequence<GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>>

    /// Finds all paths between two vertices.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - destination: The target vertex
    ///   - graph: The graph to search
    /// - Returns: A sequence of all paths from source to destination
    func allPaths(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph
    ) -> PathSequence
}

extension ObservedAlgorithm: AllPathsAlgorithm
where Base: AllPathsAlgorithm, Base.PathSequence: AlgorithmObservationSequence, Base.PathSequence.Event == Base.Event {
    /// Attaches the strategy's observers before any observers on the returned sequence.
    @inlinable public func allPaths(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor,
        in graph: Base.Graph
    ) -> ObservedAlgorithm<Base.PathSequence> {
        .init(base: base.allPaths(from: source, to: destination, in: graph), observation: observation)
    }
}

extension IncidenceGraph {
    /// Enumerates paths between two vertices. The Pathfinding trait provides
    /// `.dfs()` for lazy enumeration of simple paths with hashable vertices.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - destination: The target vertex
    ///   - algorithm: The all paths algorithm to use
    /// - Returns: A sequence of all paths from source to destination
    @inlinable
    public func allPaths<Algorithm: AllPathsAlgorithm>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: Algorithm
    ) -> Algorithm.PathSequence where Algorithm.Graph == Self {
        algorithm.allPaths(from: source, to: destination, in: self)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Finds all paths between two vertices using Depth-First Search as the default.
        ///
        /// - Parameters:
        ///   - source: The starting vertex
        ///   - destination: The target vertex
        ///   - maxLength: Optional maximum number of edges per path; longer paths are pruned.
        /// - Returns: A lazy sequence of all simple paths from source to destination
        @inlinable
        public func allPaths(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            maxLength: Int? = nil
        ) -> SimplePaths<Self> {
            SimplePaths(graph: self, source: source, destination: destination, maxLength: maxLength)
        }
    }
#endif
