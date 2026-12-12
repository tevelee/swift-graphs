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
#endif
