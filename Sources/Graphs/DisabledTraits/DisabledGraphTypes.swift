#if GRAPHS_USES_TRAITS && !GRAPHS_GRID_GRAPH
    /// A rectangular grid whose cells are connected to their neighbors.
    @available(*, unavailable, message: "Enable the \"GridGraph\" trait of swift-graphs in Package.swift.")
    public struct GridGraph: IncidenceGraph {
        public typealias Directions = UniqueElements<GridDirection>
        public struct Vertex: Hashable {}
        public struct Edge: Hashable {}
        public typealias VertexDescriptor = Vertex
        public typealias EdgeDescriptor = Edge
        public func outgoingEdges(of vertex: Vertex) -> [Edge] { disabledTrait() }
        public func source(of edge: Edge) -> Vertex? { disabledTrait() }
        public func destination(of edge: Edge) -> Vertex? { disabledTrait() }
        public func outDegree(of vertex: Vertex) -> Int { disabledTrait() }

        public static func cells<Rows: Sequence>(
            in rows: Rows,
            allowedDirections: UniqueElements<GridDirection> = .orthogonal,
            where includeCell: @escaping (Rows.Element.Element) -> Bool
        ) -> FilteredGraphView<GridGraph> where Rows.Element: Sequence { disabledTrait() }

        public init(width: Int, height: Int, allowedDirections: UniqueElements<GridDirection> = []) {}
    }

    /// A direction in which a grid's cells are connected.
    @available(*, unavailable, message: "Enable the \"GridGraph\" trait of swift-graphs in Package.swift.")
    public enum GridDirection: Hashable {}

    @available(*, unavailable, message: "Enable the \"GridGraph\" trait of swift-graphs in Package.swift.")
    extension UniqueElements<GridDirection> {
        public static var horizontal: Self { [] }
        public static var vertical: Self { [] }
        public static var orthogonal: Self { [] }
        public static var diagonal: Self { [] }
        public static var all: Self { [] }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_BIPARTITE_GRAPH
    /// A graph whose vertices are stored in two partitions.
    @available(*, unavailable, message: "Enable the \"BipartiteGraph\" trait of swift-graphs in Package.swift.")
    public struct BipartiteAdjacencyList {
        public init() {}
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_SPECIALIZED_STORAGE
    @available(*, unavailable, message: "Enable the \"SpecializedStorage\" trait of swift-graphs in Package.swift.")
    extension AdjacencyList {
        public typealias CSR = AdjacencyListWithEdges<CSREdgeStorage<VertexDescriptor>>
        public typealias COO = AdjacencyListWithEdges<COOEdgeStorage<VertexDescriptor>>
        public typealias Binary = AdjacencyListWithEdges<BinaryEdgeStore<VertexDescriptor>>
    }

    @available(*, unavailable, message: "Enable the \"SpecializedStorage\" trait of swift-graphs in Package.swift.")
    extension EdgeStorage {
        @_alwaysEmitIntoClient
        public static func csr<V>() -> Self where Self == CSREdgeStorage<V> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func coo<V>() -> Self where Self == COOEdgeStorage<V> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func binary<V>() -> Self where Self == BinaryEdgeStore<V> { disabledTrait() }
    }

    // With an expected indexed type, Swift resolves the first call in .csr().indexed() on the wrapper.
    @available(*, unavailable, message: "Enable the \"SpecializedStorage\" trait of swift-graphs in Package.swift.")
    extension IndexedEdgeStorage {
        @_alwaysEmitIntoClient
        public static func csr<V>() -> Base where Base == CSREdgeStorage<V> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func coo<V>() -> Base where Base == COOEdgeStorage<V> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func binary<V>() -> Base where Base == BinaryEdgeStore<V> { disabledTrait() }
    }

    // The ordered store supplies the same construction and indexing constraints.
    @available(*, unavailable, message: "Enable the \"SpecializedStorage\" trait of swift-graphs in Package.swift.")
    public typealias CSREdgeStorage<Vertex: Hashable> = OrderedEdgeStorage<Vertex>

    @available(*, unavailable, message: "Enable the \"SpecializedStorage\" trait of swift-graphs in Package.swift.")
    public typealias COOEdgeStorage<Vertex: Hashable> = OrderedEdgeStorage<Vertex>

    // Keep positional reads and writes type-correct after the construction diagnostic.
    @available(*, unavailable, message: "Enable the \"SpecializedStorage\" trait of swift-graphs in Package.swift.")
    public struct BinaryEdgeStore<Vertex: Hashable>: BinaryEdgeStorage, DefaultInitializableEdgeStorage {
        public typealias Edge = OrderedEdgeStorage<Vertex>.Edge
        public init() { disabledTrait() }
        public var edgeCount: Int { disabledTrait() }
        public func edges() -> [Edge] { disabledTrait() }
        public func outgoingEdges(of vertex: Vertex) -> [Edge] { disabledTrait() }
        public func incomingEdges(of vertex: Vertex) -> [Edge] { disabledTrait() }
        public func outDegree(of vertex: Vertex) -> Int { disabledTrait() }
        public func inDegree(of vertex: Vertex) -> Int { disabledTrait() }
        public func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)? { disabledTrait() }
        public mutating func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Edge> { disabledTrait() }
        public mutating func remove(edge: Edge) { disabledTrait() }
        public func leftEdge(of v: Vertex) -> Edge? { disabledTrait() }
        public func rightEdge(of v: Vertex) -> Edge? { disabledTrait() }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_GRAPH_FAMILIES
    /// A graph with an edge between every two vertices.
    @available(*, unavailable, message: "Enable the \"GraphFamilies\" trait of swift-graphs in Package.swift.")
    public struct CompleteGraph<Vertex: Hashable> {
        public init(vertices: some Sequence<Vertex>) {}
        public init(vertexCount: Int) where Vertex == Int {}
        public init(leftCount: Int, rightCount: Int) where Vertex == Int {}
    }

    /// A graph with an edge from every left vertex to every right vertex.
    @available(*, unavailable, message: "Enable the \"GraphFamilies\" trait of swift-graphs in Package.swift.")
    public struct CompleteBipartiteGraph {
        public init(leftCount: Int, rightCount: Int) {}
    }

    /// A single cycle.
    @available(*, unavailable, message: "Enable the \"GraphFamilies\" trait of swift-graphs in Package.swift.")
    public struct CycleGraph {
        public init(vertexCount: Int) {}
    }

    /// A single path.
    @available(*, unavailable, message: "Enable the \"GraphFamilies\" trait of swift-graphs in Package.swift.")
    public struct PathGraph {
        public init(vertexCount: Int) {}
    }

    /// A hub connected to every other vertex.
    @available(*, unavailable, message: "Enable the \"GraphFamilies\" trait of swift-graphs in Package.swift.")
    public struct StarGraph {
        public init(leafCount: Int) {}
    }

    /// A cycle with a hub connected to every other vertex.
    @available(*, unavailable, message: "Enable the \"GraphFamilies\" trait of swift-graphs in Package.swift.")
    public struct WheelGraph {
        public init(spokeCount: Int) {}
    }

    /// Two paths with a rung between each pair of their vertices.
    @available(*, unavailable, message: "Enable the \"GraphFamilies\" trait of swift-graphs in Package.swift.")
    public struct LadderGraph {
        public init(rungCount: Int) {}
    }

    /// The corners and sides of a cube in any number of dimensions.
    @available(*, unavailable, message: "Enable the \"GraphFamilies\" trait of swift-graphs in Package.swift.")
    public struct HypercubeGraph {
        public init(dimension d: Int) {}
    }

    /// The Petersen graph, with ten vertices and fifteen edges.
    @available(*, unavailable, message: "Enable the \"GraphFamilies\" trait of swift-graphs in Package.swift.")
    public struct PetersenGraph {
        public init() {}
    }

#endif
