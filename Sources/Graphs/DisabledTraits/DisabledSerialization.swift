#if GRAPHS_USES_TRAITS && !GRAPHS_SERIALIZATION
    import Foundation

    /// Writes graphs as DOT, GraphML or JSON, and reads them back.
    @available(*, unavailable, message: "Enable the \"Serialization\" trait of swift-graphs in Package.swift.")
    public struct GraphFormatter {
        public init() {}

        public func format<Graph>(
            _ graph: Graph,
            using format: DisabledFormat<Graph>,
            vertexProperties: [any GraphProperty.Type] = [],
            edgeProperties: [any GraphProperty.Type] = []
        ) throws -> Data { disabledTrait() }

        public func string<Graph>(
            from graph: Graph,
            using format: DisabledFormat<Graph>,
            vertexProperties: [any GraphProperty.Type] = [],
            edgeProperties: [any GraphProperty.Type] = []
        ) throws -> String { disabledTrait() }

        public func read<Graph>(
            _ data: Data,
            using format: DisabledFormat<Graph>,
            into graph: inout Graph,
            vertexProperties: [any GraphProperty.Type] = [],
            edgeProperties: [any GraphProperty.Type] = []
        ) throws { disabledTrait() }

        public func read<Graph>(
            _ string: String,
            using format: DisabledFormat<Graph>,
            into graph: inout Graph,
            vertexProperties: [any GraphProperty.Type] = [],
            edgeProperties: [any GraphProperty.Type] = []
        ) throws { disabledTrait() }
    }

    /// Stands in for the file formats.
    @available(*, unavailable, message: "Enable the \"Serialization\" trait of swift-graphs in Package.swift.")
    public struct DisabledFormat<Graph> {
        public static func dot(
            directed: Bool = true,
            graphName: String = "G",
            strict: Bool = false,
            graphAttributes: [String: String] = [:],
            defaultNodeAttributes: [String: String] = [:],
            defaultEdgeAttributes: [String: String] = [:]
        ) -> Self { disabledTrait() }
        public static func graphML(directed: Bool = true, includeSchema: Bool = true) -> Self { disabledTrait() }
        public static func json(prettyPrint: Bool = true, includeMetadata: Bool = true, directed: Bool? = nil) -> Self { disabledTrait() }
    }

    /// A property that can be saved with a graph.
    @available(*, unavailable, message: "Enable the \"Serialization\" trait of swift-graphs in Package.swift.")
    public protocol SerializableProperty<Value>: GraphProperty where Value: Codable {
        static var name: String { get }
    }

    /// An edge value that a packed graph can read straight from its bytes.
    @available(*, unavailable, message: "Enable the \"Serialization\" trait of swift-graphs in Package.swift.")
    public protocol PackedGraphValue {}

    /// A compact, read-only graph that works directly on its bytes, in a file or in memory.
    @available(*, unavailable, message: "Enable the \"Serialization\" trait of swift-graphs in Package.swift.")
    public struct PackedGraph<Key: Hashable & LosslessStringConvertible, Value>: BidirectionalGraph, VertexListGraph, EdgeListGraph, EdgeLookupGraph,
        EdgeValuedGraph
    {
        public struct Vertex: Hashable {
            public var position: Int { disabledTrait() }
        }
        public struct Edge: EdgeProtocol, Hashable {
            public var source: Vertex { disabledTrait() }
            public var destination: Vertex { disabledTrait() }
            public var position: Int { disabledTrait() }
        }

        public init(_ data: Data) throws { disabledTrait() }
        public init(contentsOf url: URL) throws { disabledTrait() }
        public var data: Data { disabledTrait() }
        public func write(to url: URL) throws { disabledTrait() }
        public func verify() throws { disabledTrait() }
        public func vertex(for key: Key) -> Vertex? { disabledTrait() }
        public func key(of vertex: Vertex) -> Key { disabledTrait() }
        public subscript(edge: Edge) -> Value { disabledTrait() }
        public func vertices() -> [Vertex] { disabledTrait() }
        public func edges() -> [Edge] { disabledTrait() }
        public func outgoingEdges(of vertex: Vertex) -> [Edge] { disabledTrait() }
        public func incomingEdges(of vertex: Vertex) -> [Edge] { disabledTrait() }
        public func source(of edge: Edge) -> Vertex? { disabledTrait() }
        public func destination(of edge: Edge) -> Vertex? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Serialization\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        public func packed<Key: Hashable & LosslessStringConvertible, Value>(
            key: (VertexDescriptor) throws -> Key,
            value: CostDefinition<Self, Value>
        ) throws -> PackedGraph<Key, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Serialization\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable & LosslessStringConvertible {
        public func packed<Value>(value: CostDefinition<Self, Value>) throws -> PackedGraph<VertexDescriptor, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Serialization\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph & EdgeValuedGraph, VertexDescriptor: Hashable & LosslessStringConvertible {
        public func packed() throws -> PackedGraph<VertexDescriptor, Payload> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Serialization\" trait of swift-graphs in Package.swift.")
    extension CostDefinition where Cost == Never {
        public static var none: Self { disabledTrait() }
    }
#endif
