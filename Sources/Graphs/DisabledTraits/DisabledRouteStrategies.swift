#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestPathAlgorithm {
        public static func bidirectionalBFS<G>() -> Self where Self == DisabledAlgorithm<G, UInt> { disabledTrait() }
        public static func widest<G, W>(weight: CostDefinition<G, W>) -> Self where Self == DisabledAlgorithm<G, W> { disabledTrait() }
        public static func minimax<G, W>(weight: CostDefinition<G, W>) -> Self where Self == DisabledAlgorithm<G, W> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph {
        public static func dStarLite(weight: CostDefinition<Graph, Value>) -> Self { disabledTrait() }
        public static func multiObjectiveDijkstra(
            minimizing first: CostDefinition<Graph, Value>,
            _ second: CostDefinition<Graph, Value>,
            _ additional: CostDefinition<Graph, Value>...
        ) -> Self { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph, Value: NonnegativeWeight {
        public static func anytimeAStar(weight: CostDefinition<Graph, Value>, heuristic: Heuristic<Graph, Value.Distance>, initialInflation: Int = 3) -> Self {
            disabledTrait()
        }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph {
        public func paretoPaths<W>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            using strategy: DisabledAlgorithm<Self, W>
        ) -> DisabledAlgorithm<Self, W> { disabledTrait() }
        public func solutions<W>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            using strategy: DisabledAlgorithm<Self, W>
        ) -> DisabledAlgorithm<Self, W> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension BidirectionalGraph {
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
