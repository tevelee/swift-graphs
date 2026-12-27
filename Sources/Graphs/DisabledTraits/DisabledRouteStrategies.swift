#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func idaStar<G, W: NonnegativeWeight>(weight: CostDefinition<G, W>, heuristic: Heuristic<G, W.Distance>) -> Self
        where Self == DisabledAlgorithm<G, W> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func idaStar<G: EdgeValuedGraph>(heuristic: Heuristic<G, G.Payload.Distance>) -> Self
        where Self == DisabledAlgorithm<G, G.Payload>, G.Payload: NonnegativeWeight { disabledTrait() }
        #if GRAPHS_GRID_GRAPH
            @_alwaysEmitIntoClient
            public static func jumpPointSearch(blocked: Set<GridGraph.Vertex> = []) -> Self where Self == DisabledGridRoute { disabledTrait() }
            @_alwaysEmitIntoClient
            public static func jumpPointSearch(blocked: @escaping (GridGraph.Vertex) -> Bool) -> Self
            where Self == DisabledGridRoute { disabledTrait() }
        #endif
        @_alwaysEmitIntoClient
        public static func bidirectionalBFS<G>() -> Self where Self == DisabledAlgorithm<G, UInt> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func widest<G, W>(weight: CostDefinition<G, W>) -> Self where Self == DisabledAlgorithm<G, W> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func widest<G: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<G, G.Payload> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func minimax<G, W>(weight: CostDefinition<G, W>) -> Self where Self == DisabledAlgorithm<G, W> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func minimax<G: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<G, G.Payload> { disabledTrait() }
    }

    #if GRAPHS_GRID_GRAPH
        @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
        extension WaypointAlgorithm where Self == DisabledGridRoute {
            @_alwaysEmitIntoClient
            public static func thetaStar(blocked: Set<GridGraph.Vertex> = []) -> Self { disabledTrait() }
            @_alwaysEmitIntoClient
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
        @_alwaysEmitIntoClient
        public static func timeDependentDijkstra<G: IncidenceGraph, T: Comparable>(departingAt time: T, arrival: @escaping (G.EdgeDescriptor, T) -> T?) -> Self
        where Self == DisabledAlgorithm<G, T> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph {
        @_alwaysEmitIntoClient
        public static func conflictBasedSearch(maximumSteps: Int) -> Self where Value == Int { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph {
        @_alwaysEmitIntoClient
        public func agentSchedules(
            for trips: [(from: VertexDescriptor, to: VertexDescriptor)],
            using strategy: DisabledAlgorithm<Self, Int>
        ) -> [[VertexDescriptor]]? {
            disabledTrait()
        }
        @_alwaysEmitIntoClient
        public func earliestArrival<T: Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            using strategy: DisabledAlgorithm<Self, T>
        ) -> (time: T, path: GraphPath<VertexDescriptor, EdgeDescriptor>)? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
    public struct LandmarkIndex<G: BidirectionalGraph, Distance: AdditiveArithmetic & Comparable> where G.VertexDescriptor: Hashable {
        private init() {}

        @_alwaysEmitIntoClient
        public var landmarks: [G.VertexDescriptor] { disabledTrait() }

        @_alwaysEmitIntoClient
        public func heuristic(to goal: G.VertexDescriptor) -> Heuristic<G, Distance> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
    extension BidirectionalGraph where VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func landmarks<W: NonnegativeWeight>(count: Int, weight: CostDefinition<Self, W>) -> LandmarkIndex<Self, W.Distance>
        where Self: VertexListGraph { disabledTrait() }

        @_alwaysEmitIntoClient
        public func landmarks<W: NonnegativeWeight>(
            _ landmarks: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, W>
        ) -> LandmarkIndex<Self, W.Distance> { disabledTrait() }
    }

    // Both planning strategies use this engine. Keep their factories and observing
    // overloads type-checkable without compiling the search when Routing is off.
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
    public final class DStarLitePlanner<G: BidirectionalGraph, W: NonnegativeWeight> where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        public typealias Vertex = G.VertexDescriptor
        public typealias Edge = G.EdgeDescriptor

        @_alwaysEmitIntoClient
        init(
            start: Vertex,
            goal: Vertex,
            graph: G,
            weight: CostDefinition<G, W>,
            heuristic: ((Vertex, Vertex) -> W.Distance)?,
            observation: AlgorithmObservation<RouteSearchEvent<Vertex>>?,
            accumulatingForward: Bool = false
        ) { disabledTrait() }

        @_alwaysEmitIntoClient
        public func moveStart(to vertex: Vertex) { disabledTrait() }
        @_alwaysEmitIntoClient
        public func setCost(_ cost: W?, for edge: Edge) { disabledTrait() }
        @_alwaysEmitIntoClient
        public func restoreCost(for edge: Edge) { disabledTrait() }
        @_alwaysEmitIntoClient
        public func distance() -> W.Distance? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func path() -> GraphPath<Vertex, Edge>? { disabledTrait() }
    }
#endif
