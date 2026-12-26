#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestPathAlgorithm {
        public static func idaStar<G, W: NonnegativeWeight>(weight: CostDefinition<G, W>, heuristic: Heuristic<G, W.Distance>) -> Self
        where Self == DisabledAlgorithm<G, W> { disabledTrait() }
        public static func idaStar<G: EdgeValuedGraph>(heuristic: Heuristic<G, G.Payload>) -> Self
        where Self == DisabledAlgorithm<G, Nonnegative<G.Payload>>, G.Payload: AdditiveArithmetic & Comparable { disabledTrait() }
        #if GRAPHS_GRID_GRAPH
            public static func jumpPointSearch(blocked: Set<GridGraph.Vertex> = []) -> Self where Self == DisabledGridRoute { disabledTrait() }
            public static func jumpPointSearch(blocked: @escaping (GridGraph.Vertex) -> Bool) -> Self
            where Self == DisabledGridRoute { disabledTrait() }
        #endif
        public static func bidirectionalBFS<G>() -> Self where Self == DisabledAlgorithm<G, UInt> { disabledTrait() }
        public static func widest<G, W>(weight: CostDefinition<G, W>) -> Self where Self == DisabledAlgorithm<G, W> { disabledTrait() }
        public static func widest<G: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<G, G.Payload> { disabledTrait() }
        public static func minimax<G, W>(weight: CostDefinition<G, W>) -> Self where Self == DisabledAlgorithm<G, W> { disabledTrait() }
        public static func minimax<G: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<G, G.Payload> { disabledTrait() }
    }

    #if GRAPHS_GRID_GRAPH
        @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
        extension WaypointAlgorithm where Self == DisabledGridRoute {
            public static func thetaStar(blocked: Set<GridGraph.Vertex> = []) -> Self { disabledTrait() }
            public static func thetaStar(blocked: @escaping (GridGraph.Vertex) -> Bool) -> Self { disabledTrait() }
        }

        @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
        public struct DisabledGridRoute: ShortestPathAlgorithm, WaypointAlgorithm {
            public typealias Graph = GridGraph
            public typealias Event = RouteSearchEvent<GridGraph.Vertex>

            private init() {}

            public func shortestPath(
                from source: GridGraph.Vertex,
                to destination: GridGraph.Vertex,
                in graph: GridGraph,
                observation: AlgorithmObservation<Event>?
            ) -> GraphPath<GridGraph.Vertex, GridGraph.Edge>? { disabledTrait() }

            public func waypoints(
                from source: GridGraph.Vertex,
                to destination: GridGraph.Vertex,
                in graph: GridGraph,
                observation: AlgorithmObservation<Event>?
            ) -> [GridGraph.Vertex]? { disabledTrait() }
        }
    #endif
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
    extension ShortestPathAlgorithm {
        public static func timeDependentDijkstra<G: IncidenceGraph, T: Comparable>(departingAt time: T, arrival: @escaping (G.EdgeDescriptor, T) -> T?) -> Self
        where Self == DisabledAlgorithm<G, T> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph {
        public static func conflictBasedSearch(maximumSteps: Int) -> Self where Value == Int { disabledTrait() }
        public static func multiObjectiveDijkstra(
            initial: Value,
            extending: @escaping (Value, Graph.EdgeDescriptor) -> Value?,
            dominates: @escaping (Value, Value) -> Bool
        ) -> Self where Value: Comparable { disabledTrait() }
        public static func multiObjectiveDijkstra(
            minimizing first: CostDefinition<Graph, Value>,
            _ second: CostDefinition<Graph, Value>,
            _ additional: CostDefinition<Graph, Value>...
        ) -> Self { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph, Value: NonnegativeWeight {
        public static func dStarLite(
            weight: CostDefinition<Graph, Value>,
            heuristic: ((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Value.Distance)? = nil
        ) -> Self { disabledTrait() }
        public static func lpaStar(
            weight: CostDefinition<Graph, Value>,
            heuristic: ((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Value.Distance)? = nil
        ) -> Self { disabledTrait() }
        public static func araStar(weight: CostDefinition<Graph, Value>, heuristic: Heuristic<Graph, Value.Distance>, initialInflation: Int = 3) -> Self {
            disabledTrait()
        }
        public static func anytimeAStar(weight: CostDefinition<Graph, Value>, heuristic: Heuristic<Graph, Value.Distance>, initialInflation: Int = 3) -> Self {
            disabledTrait()
        }
    }

    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm
    where Graph: IncidenceGraph & EdgeValuedGraph, Graph.Payload: AdditiveArithmetic & Comparable, Value == Nonnegative<Graph.Payload> {
        public static func dStarLite(heuristic: ((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Graph.Payload)? = nil) -> Self { disabledTrait() }
        public static func lpaStar(heuristic: ((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Graph.Payload)? = nil) -> Self { disabledTrait() }
        public static func araStar(heuristic: Heuristic<Graph, Graph.Payload>, initialInflation: Int = 3) -> Self { disabledTrait() }
        public static func anytimeAStar(heuristic: Heuristic<Graph, Graph.Payload>, initialInflation: Int = 3) -> Self { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph {
        public func agentSchedules(
            for trips: [(from: VertexDescriptor, to: VertexDescriptor)],
            using strategy: DisabledAlgorithm<Self, Int>
        ) -> [[VertexDescriptor]]? {
            disabledTrait()
        }
        public func earliestArrival<T: Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            using strategy: DisabledAlgorithm<Self, T>
        ) -> (time: T, path: GraphPath<VertexDescriptor, EdgeDescriptor>)? { disabledTrait() }
        public func paretoPaths<W>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            using strategy: DisabledAlgorithm<Self, W>
        ) -> DisabledAlgorithm<Self, W> { disabledTrait() }
        public func pathSolutions<W>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            using strategy: DisabledAlgorithm<Self, W>
        ) -> DisabledAlgorithm<Self, W> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
    extension BidirectionalGraph {
        public func landmarks<W>(count: Int, weight: CostDefinition<Self, W>) -> DisabledAlgorithm<Self, W> { disabledTrait() }
        public func landmarks<W>(_ landmarks: some Sequence<VertexDescriptor>, weight: CostDefinition<Self, W>) -> DisabledAlgorithm<Self, W> {
            disabledTrait()
        }
        public func planner<W>(
            from start: VertexDescriptor,
            to goal: VertexDescriptor,
            using strategy: DisabledAlgorithm<Self, W>
        ) -> DisabledAlgorithm<Self, W> { disabledTrait() }
    }
#endif
