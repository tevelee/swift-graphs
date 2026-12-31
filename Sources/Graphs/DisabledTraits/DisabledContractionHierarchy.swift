#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func contractionHierarchy<EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Self, EdgeWeight>,
            vertexRank: ((VertexDescriptor) -> Int)? = nil
        ) -> ContractionHierarchy<Self, EdgeWeight> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct ContractionHierarchy<G: IncidenceGraph & VertexListGraph, EdgeWeight: NonnegativeWeight>
    where G.VertexDescriptor: Hashable {
        public typealias Weight = EdgeWeight.Distance
        public typealias Vertex = G.VertexDescriptor
        public typealias Edge = G.EdgeDescriptor

        public static func prepare(
            graph: G,
            weight: CostDefinition<G, EdgeWeight>,
            vertexRank: ((Vertex) -> Int)? = nil
        ) -> Self { disabledTrait() }

        public func shortestPath(from source: Vertex, to destination: Vertex) -> GraphPath<Vertex, Edge>? { disabledTrait() }
        public func shortestDistance(from source: Vertex, to destination: Vertex) -> Weight? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func snapshot() -> ContractionHierarchySnapshot<Vertex, Weight> where Vertex: Codable, Weight: Codable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func restore(
            from snapshot: ContractionHierarchySnapshot<Vertex, Weight>,
            graph: G,
            weight: CostDefinition<G, EdgeWeight>
        ) -> Self where Vertex: Codable, Weight: Codable { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct ContractionHierarchyShortestPath<G: IncidenceGraph & VertexListGraph, EdgeWeight: NonnegativeWeight>: ShortestPathAlgorithm
    where G.VertexDescriptor: Hashable {
        public typealias Graph = G
        public typealias Event = Never

        public init(weight: CostDefinition<G, EdgeWeight>, vertexRank: ((G.VertexDescriptor) -> Int)? = nil) { disabledTrait() }
        public func shortestPath(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Never>?
        ) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct ContractionHierarchySnapshot<Vertex: Codable, W: Codable>: Codable {
        public struct VertexLevel: Codable {
            public var vertex: Vertex { disabledTrait() }
            public var level: Int { disabledTrait() }
        }

        public struct EncodedShortcut: Codable {
            public var source: Vertex { disabledTrait() }
            public var target: Vertex { disabledTrait() }
            public var weight: W { disabledTrait() }
            public var via: Vertex { disabledTrait() }
        }

        public var vertexLevels: [VertexLevel] { disabledTrait() }
        public var shortcuts: [EncodedShortcut] { disabledTrait() }
    }
#endif
