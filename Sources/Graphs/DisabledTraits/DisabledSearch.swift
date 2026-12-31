#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    extension DisabledAlgorithm: SearchAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func search(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> EmptyCollection<Graph.VertexDescriptor> { disabledTrait() }
    }

    // Keep settled distances and origins while giving each search its own events.
    // The published DisabledAlgorithm search above still returns an EmptyCollection.
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct DisabledSearchVisits<Graph: IncidenceGraph, Distance, Event>: SettledSearch where Graph.VertexDescriptor: Hashable {
        public typealias Element = MultiSourceVisits<BreadthFirstSearchVisits<Graph>, Distance>.Visit
        public typealias Iterator = EmptyCollection<Element>.Iterator

        public var searchedGraph: Graph { disabledTrait() }
        public func makeIterator() -> Iterator { disabledTrait() }
        public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator { disabledTrait() }
    }

    // Dial and 0–1 BFS report settled vertices and improved distances. They do
    // not accept the traversal policies of Dijkstra and uniform-cost search.
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct DisabledSearch<Graph: IncidenceGraph, Distance>: MultiSourceSearchAlgorithm, SearchAlgorithm, ShortestDistancesAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public typealias Visits = DisabledSearchVisits<Graph, Distance, Event>

        // These events only support type checking. Indirection reduces the code needed
        // to copy their generic payloads when the algorithm is unavailable.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public indirect enum Event: VertexExaminedEvent, EdgeRelaxedEvent {
            case vertexExamined(Graph.VertexDescriptor)
            case edgeRelaxed(EdgeRelaxation<Graph.EdgeDescriptor, Distance>)

            public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? { disabledTrait() }
            public static func relaxation(from event: Self) -> EdgeRelaxation<Graph.EdgeDescriptor, Distance>? { disabledTrait() }
        }

        private init() {}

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
        where Self == DisabledSearch<G, Int>, G.Payload: BinaryInteger { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledSearch<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self where Self == DisabledSearch<G, Int>, G.Payload: BinaryInteger {
            disabledTrait()
        }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledTraversalSearch<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledTraversalSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, Weight.Distance>
        ) -> Self where Self == DisabledTraversalSearch<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload.Distance>) -> Self
        where Self == DisabledTraversalSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph, Weight: NonnegativeWeight, HScore, FScore: Comparable>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledTraversalSearch<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph: EdgeValuedGraph, HScore, FScore: Comparable>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledTraversalSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledTraversalSearch<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledTraversalSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension MultiSourceSearchAlgorithm where Self: SearchAlgorithm & ShortestDistancesAlgorithm, Graph.VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledSearch<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledSearch<G, Int>, G.Payload: BinaryInteger { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledSearch<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self where Self == DisabledSearch<G, Int>, G.Payload: BinaryInteger {
            disabledTrait()
        }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledTraversalSearch<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledTraversalSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledTraversalSearch<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledTraversalSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }

    // Preserve traversal policies and relaxation events through a weighted query so
    // Swift can diagnose the unavailable factory even after a filter or observer.
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct DisabledTraversalSearch<Graph: IncidenceGraph, Distance>: SearchAlgorithm, TraversalConfigurable,
        ExpansionLimitConfigurable, ShortestPathUntilAlgorithm, ShortestDistanceAlgorithm, MultiSourceSearchAlgorithm, ShortestDistancesAlgorithm
    where Graph.VertexDescriptor: Hashable {
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public indirect enum Event: VertexExaminedEvent, VertexFinishedEvent, EdgeExaminedEvent, EdgeRelaxedEvent, EdgeNotRelaxedEvent {
            case vertexExamined(Graph.VertexDescriptor)
            case edgeExamined(Graph.EdgeDescriptor)
            case edgeRelaxed(EdgeRelaxation<Graph.EdgeDescriptor, Distance>)
            case edgeNotRelaxed(Graph.EdgeDescriptor)
            case vertexFinished(Graph.VertexDescriptor)

            public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? { disabledTrait() }
            public static func finishedVertex(from event: Self) -> Graph.VertexDescriptor? { disabledTrait() }
            public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? { disabledTrait() }
            public static func unrelaxedEdge(from event: Self) -> Graph.EdgeDescriptor? { disabledTrait() }
            public static func relaxation(from event: Self) -> EdgeRelaxation<Graph.EdgeDescriptor, Distance>? { disabledTrait() }
        }

        public typealias Visits = DisabledSearchVisits<Graph, Distance, Event>

        public func withinCost(_ limit: Distance) -> Self { disabledTrait() }
        public func stoppingAfterExpanding(_ limit: Int) -> Self { disabledTrait() }
        public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
            disabledTrait()
        }

        public func shortestPath(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func shortestDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Distance? { disabledTrait() }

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
    extension TraversalAlgorithm where Graph.VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public static func aStar<G: IncidenceGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>,
            heuristic: Heuristic<G, W.Distance>
        ) -> DisabledTraversalSearch<G, W.Distance>
        where Self == SearchTraversal<DisabledTraversalSearch<G, W.Distance>> { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func aStar<G: IncidenceGraph & EdgeValuedGraph>(
            heuristic: Heuristic<G, G.Payload.Distance>
        ) -> DisabledTraversalSearch<G, G.Payload.Distance>
        where Self == SearchTraversal<DisabledTraversalSearch<G, G.Payload.Distance>>, G.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<G: IncidenceGraph, W: NonnegativeWeight, H: AdditiveArithmetic, F: Comparable>(
            weight: CostDefinition<G, W>,
            heuristic: Heuristic<G, H>,
            calculateTotalCost: @escaping (W.Distance, H) -> F
        ) -> DisabledTraversalSearch<G, W.Distance>
        where Self == SearchTraversal<DisabledTraversalSearch<G, W.Distance>> { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func aStar<G: IncidenceGraph & EdgeValuedGraph, H: AdditiveArithmetic, F: Comparable>(
            heuristic: Heuristic<G, H>,
            calculateTotalCost: @escaping (G.Payload.Distance, H) -> F
        ) -> DisabledTraversalSearch<G, G.Payload.Distance>
        where Self == SearchTraversal<DisabledTraversalSearch<G, G.Payload.Distance>>, G.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<G: IncidenceGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>
        ) -> DisabledTraversalSearch<G, W.Distance>
        where Self == SearchTraversal<DisabledTraversalSearch<G, W.Distance>> { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func dijkstra<G: IncidenceGraph & EdgeValuedGraph>() -> DisabledTraversalSearch<G, G.Payload.Distance>
        where Self == SearchTraversal<DisabledTraversalSearch<G, G.Payload.Distance>>, G.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>
        ) -> DisabledTraversalSearch<G, W.Distance>
        where Self == SearchTraversal<DisabledTraversalSearch<G, W.Distance>> { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<G: IncidenceGraph & EdgeValuedGraph>() -> DisabledTraversalSearch<G, G.Payload.Distance>
        where Self == SearchTraversal<DisabledTraversalSearch<G, G.Payload.Distance>>, G.Payload: NonnegativeWeight { disabledTrait() }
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
        where Self == DisabledAlgorithm<G, Int>, G.Payload: BinaryInteger { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload: BinaryInteger { disabledTrait() }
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

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func shortestDistance<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestDistance<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            until isGoal: (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestDistances<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W.Distance] { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func shortestDistance<W: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestDistance<W: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            until isGoal: (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestDistances<W: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W.Distance] { disabledTrait() }
    }
#endif
