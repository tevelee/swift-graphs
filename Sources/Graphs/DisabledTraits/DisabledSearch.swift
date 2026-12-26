#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    extension DisabledAlgorithm: SearchAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func search(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> EmptyCollection<Graph.VertexDescriptor> { disabledTrait() }
    }

    // A weighted search needs visits carrying the selected distance type.
    // Keep that diagnostic separate from the published EmptyCollection result.
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct DisabledSearch<Graph: IncidenceGraph, Distance>: MultiSourceSearchAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public typealias Visits = MultiSourceVisits<BreadthFirstSearchVisits<Graph>, Distance>
        public typealias Event = Visits.Event

        private init() {}

        public func withinCost(_ limit: Distance) -> Self { disabledTrait() }
        public func stoppingAfterExpanding(_ limit: Int) -> Self { disabledTrait() }

        public func search(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Visits { disabledTrait() }

        public func search(
            fromAnyOf sources: [Graph.VertexDescriptor],
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MultiSourceVisits<Visits, Distance> { disabledTrait() }

        public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?
        ) -> Bool { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension SearchAlgorithm where Graph.VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledSearch<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledSearch<G, Int>, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledSearch<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self where Self == DisabledSearch<G, Int>, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledSearch<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, Weight.Distance>
        ) -> Self where Self == DisabledSearch<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload.Distance>) -> Self
        where Self == DisabledSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph, Weight: NonnegativeWeight, HScore, FScore: Comparable>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledSearch<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph: EdgeValuedGraph, HScore, FScore: Comparable>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledSearch<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }

    extension DisabledAlgorithm: SearchTreeAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func searchTree(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> IndexedRootedTree<Graph>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension SearchAlgorithm {
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, Weight.Distance>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload.Distance>) -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph, Weight: NonnegativeWeight, HScore, FScore: Comparable>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph: EdgeValuedGraph, HScore, FScore: Comparable>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }
#endif
