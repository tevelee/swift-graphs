#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    /// A geometric route between cell centers. Segments may span several grid edges.
    #if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
        @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    #endif
    public protocol WaypointAlgorithm: AlgorithmObserving {
        /// Returns the waypoints in travel order, including both endpoints.
        func waypoints(
            from source: GridGraph.Vertex,
            to destination: GridGraph.Vertex,
            in graph: GridGraph,
            observation: AlgorithmObservation<Event>?
        ) -> [GridGraph.Vertex]?
    }
    #if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
        @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    #endif
    extension GridGraph {
        /// Routes through free space. Consecutive waypoints need not be adjacent cells.
        public func waypoints(from source: Vertex, to destination: Vertex, using strategy: some WaypointAlgorithm) -> [Vertex]? {
            strategy.waypoints(from: source, to: destination, in: self, observation: nil)
        }
    }
    #if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
        @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    #endif
    extension ObservedAlgorithm: WaypointAlgorithm where Base: WaypointAlgorithm {
        /// Forwards expansion events to the attached observers.
        @inlinable
        public func waypoints(
            from source: GridGraph.Vertex,
            to destination: GridGraph.Vertex,
            in graph: GridGraph,
            observation: AlgorithmObservation<Base.Event>?
        ) -> [GridGraph.Vertex]? {
            base.waypoints(from: source, to: destination, in: graph, observation: combinedObservation(observation))
        }
    }
#endif
