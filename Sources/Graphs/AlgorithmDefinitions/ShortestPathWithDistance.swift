extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns a path with the fewest edges and its hop count, or nil if unreachable.
    public func shortestPathWithDistance(
        from source: VertexDescriptor,
        to destination: VertexDescriptor
    ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Int)? {
        shortestPathWithDistance(from: source, to: destination, using: .bfs())
    }

    /// Returns a path to the nearest matching vertex and its hop count.
    public func shortestPathWithDistance(
        from source: VertexDescriptor,
        until isGoal: (VertexDescriptor) -> Bool
    ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Int)? {
        shortestPathWithDistance(from: source, until: isGoal, using: .bfs())
    }

    /// Returns a path with the fewest edges and its hop count, or nil if unreachable.
    public func shortestPathWithDistance<Algorithm: SearchAlgorithm<Self>>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: Algorithm
    ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Int)? where Algorithm.SearchSequence == BreadthFirstSearch<Self> {
        shortestPathWithDistance(from: source, until: { $0 == destination }, using: algorithm)
    }

    /// Returns a path to the nearest matching vertex and its hop count.
    public func shortestPathWithDistance<Algorithm: SearchAlgorithm<Self>>(
        from source: VertexDescriptor,
        until isGoal: (VertexDescriptor) -> Bool,
        using algorithm: Algorithm
    ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Int)? where Algorithm.SearchSequence == BreadthFirstSearch<Self> {
        var iterator = search(from: source, using: algorithm).makeIterator()
        return iterator.firstPath(until: isGoal).map { ($0, $0.edges.count) }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        /// Uses Dijkstra to return a minimum-cost path and its accumulated distance.
        public func shortestPathWithDistance<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Weight.Distance)? {
            shortestPathWithDistance(from: source, to: destination, using: .dijkstra(weight: weight))
        }

        /// Uses Dijkstra to return a minimum-cost path to a matching vertex and its distance.
        public func shortestPathWithDistance<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            until isGoal: (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, Weight>
        ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Weight.Distance)? {
            shortestPathWithDistance(from: source, until: isGoal, using: .dijkstra(weight: weight))
        }

        /// Reads the path and accumulated distance from the Dijkstra visit at the destination.
        public func shortestPathWithDistance<Algorithm: SearchAlgorithm<Self>, Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            using algorithm: Algorithm
        ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Weight.Distance)?
        where Algorithm.SearchSequence.Element == Dijkstra<Self, Weight>.Result {
            shortestPathWithDistance(from: source, until: { $0 == destination }, using: algorithm)
        }

        /// Stops at the first matching Dijkstra visit.
        public func shortestPathWithDistance<Algorithm: SearchAlgorithm<Self>, Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            until isGoal: (VertexDescriptor) -> Bool,
            using algorithm: Algorithm
        ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Weight.Distance)?
        where Algorithm.SearchSequence.Element == Dijkstra<Self, Weight>.Result {
            let goal = search(from: source, using: algorithm).first { isGoal($0.currentVertex) }
            return goal.flatMap { $0.pathWithDistance(to: $0.currentVertex, in: self) }
        }

        /// Returns the path and travel distance at the destination, excluding the A* heuristic.
        public func shortestPathWithDistance<Algorithm: SearchAlgorithm<Self>, Weight: NonnegativeWeight, HScore, FScore>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            using algorithm: Algorithm
        ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Weight.Distance)?
        where Algorithm.SearchSequence.Element == AStar<Self, Weight, HScore, FScore>.Result {
            shortestPathWithDistance(from: source, until: { $0 == destination }, using: algorithm)
        }

        /// Stops at the first matching A* visit.
        public func shortestPathWithDistance<Algorithm: SearchAlgorithm<Self>, Weight: NonnegativeWeight, HScore, FScore>(
            from source: VertexDescriptor,
            until isGoal: (VertexDescriptor) -> Bool,
            using algorithm: Algorithm
        ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Weight.Distance)?
        where Algorithm.SearchSequence.Element == AStar<Self, Weight, HScore, FScore>.Result {
            let goal = search(from: source, using: algorithm).first { isGoal($0.currentVertex) }
            return goal.flatMap { $0.pathWithDistance(to: $0.currentVertex, in: self) }
        }
    #endif
}

extension ShortestPathResult where Vertex: Hashable {
    fileprivate func pathWithDistance(
        to vertex: Vertex,
        in graph: some IncidenceGraph<Vertex, Edge>
    ) -> (path: Path<Vertex, Edge>, distance: Weight)? {
        guard case .finite(let distance) = distance(to: vertex),
            let path = shortestPath(to: vertex, in: graph)
        else { return nil }
        return (path, distance)
    }
}
