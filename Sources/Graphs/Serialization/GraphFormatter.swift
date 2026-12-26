#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    /// A utility for serializing graphs into various formats.
    ///
    /// `GraphFormatter` provides a unified interface for converting graph structures
    /// and their associated properties into standard serialization formats like
    /// DOT, JSON, and GraphML.
    ///
    /// Tasks can share a formatter and its JSON or GraphML settings. Each call
    /// reads or writes the graph you pass to it. DOT styles can capture local
    /// state, so create a DOT format within the task that uses it.
    ///
    /// Choose a destination that can store every edge. For example, an ``AdjacencyList``
    /// can preserve parallel edges. Reading those edges into an ``AdjacencyMatrix``
    /// throws ``SerializationError`` and removes the vertices added by that read.
    /// If `addEdge(from:to:)` returns `nil`, the reader skips that edge and its properties.
    ///
    /// Example usage:
    /// ```swift
    /// var graph = AdjacencyList()
    /// let source = graph.addVertex()
    /// let destination = graph.addVertex()
    /// graph.addEdge(from: source, to: destination)
    ///
    /// let formatter = GraphFormatter()
    ///
    /// // Serialize to DOT format
    /// let dotString = try formatter.string(
    ///     from: graph,
    ///     using: .dot(directed: true, graphName: "MyGraph"),
    ///     vertexProperties: [],
    ///     edgeProperties: [Weight.self]
    /// )
    ///
    /// // Serialize to JSON format
    /// let jsonString = try formatter.string(
    ///     from: graph,
    ///     using: .json(prettyPrint: true)
    /// )
    /// ```
    public struct GraphFormatter: Sendable {
        /// Creates a new graph formatter.
        public init() {}

        /// Formats the given graph into the specified serialization format.
        ///
        /// - Parameters:
        ///   - graph: The graph to serialize.
        ///   - format: The serialization format to use.
        /// - Returns: `Data` representing the serialized graph.
        /// - Throws: `SerializationError` if serialization fails.
        public func format<F: SerializationFormat>(
            _ graph: F.G,
            using format: F
        ) throws -> Data {
            try format.serialize(graph)
        }

        /// Formats the given graph with properties into the specified serialization format.
        ///
        /// - Parameters:
        ///   - graph: The graph to serialize.
        ///   - format: The property serialization format to use.
        ///   - vertexProperties: Array of vertex property types to include.
        ///   - edgeProperties: Array of edge property types to include.
        /// - Returns: `Data` representing the serialized graph.
        /// - Throws: `SerializationError` if serialization fails.
        public func format<F: PropertySerializationFormat>(
            _ graph: F.G,
            using format: F,
            vertexProperties: [any GraphProperty.Type] = [],
            edgeProperties: [any GraphProperty.Type] = []
        ) throws -> Data {
            try format.serialize(graph, vertexProperties: vertexProperties, edgeProperties: edgeProperties)
        }

        /// Formats the given graph into a string using the specified serialization format.
        ///
        /// - Parameters:
        ///   - graph: The graph to serialize.
        ///   - format: The serialization format to use.
        /// - Returns: A `String` representing the serialized graph.
        /// - Throws: `SerializationError` if serialization fails or encoding to UTF-8 fails.
        public func string<F: SerializationFormat>(
            from graph: F.G,
            using format: F
        ) throws -> String {
            let data = try format.serialize(graph)
            guard let string = String(data: data, encoding: .utf8) else {
                throw SerializationError.encodingFailed(NSError(domain: "UTF8", code: -1))
            }
            return string
        }

        /// Formats the given graph with properties into a string using the specified serialization format.
        ///
        /// - Parameters:
        ///   - graph: The graph to serialize.
        ///   - format: The property serialization format to use.
        ///   - vertexProperties: Array of vertex property types to include.
        ///   - edgeProperties: Array of edge property types to include.
        /// - Returns: A `String` representing the serialized graph.
        /// - Throws: `SerializationError` if serialization fails or encoding to UTF-8 fails.
        public func string<F: PropertySerializationFormat>(
            from graph: F.G,
            using format: F,
            vertexProperties: [any GraphProperty.Type] = [],
            edgeProperties: [any GraphProperty.Type] = []
        ) throws -> String {
            let data = try format.serialize(graph, vertexProperties: vertexProperties, edgeProperties: edgeProperties)
            guard let string = String(data: data, encoding: .utf8) else {
                throw SerializationError.encodingFailed(NSError(domain: "UTF8", code: -1))
            }
            return string
        }

        /// Reads a graph from serialized `Data` into the given mutable graph.
        ///
        /// - Parameters:
        ///   - data: The serialized representation to read.
        ///   - format: The deserialization format describing how to parse `data`.
        ///   - graph: The mutable graph to populate. Existing contents are preserved.
        /// - Throws: ``SerializationError`` if the data is malformed or the destination cannot retain all accepted edges.
        @inlinable
        public func read<F: DeserializationFormat>(
            _ data: Data,
            using format: F,
            into graph: inout F.G
        ) throws {
            try format.deserialize(data, into: &graph)
        }

        /// Reads a graph from a serialized `String` into the given mutable graph.
        ///
        /// - Parameters:
        ///   - string: The serialized representation to read.
        ///   - format: The deserialization format describing how to parse `string`.
        ///   - graph: The mutable graph to populate. Existing contents are preserved.
        /// - Throws: ``SerializationError`` if the string is not valid UTF-8, the data is malformed,
        ///   or the destination cannot retain all accepted edges.
        @inlinable
        public func read<F: DeserializationFormat>(
            _ string: String,
            using format: F,
            into graph: inout F.G
        ) throws {
            guard let data = string.data(using: .utf8) else {
                throw SerializationError.invalidFormat("input string is not valid UTF-8")
            }
            try format.deserialize(data, into: &graph)
        }

        /// Reads a graph with its keys and stored values from serialized `Data` into the given keyed graph.
        ///
        /// - Parameters:
        ///   - data: The serialized representation to read.
        ///   - format: The deserialization format describing how to parse `data`.
        ///   - graph: The graph to populate. Existing contents are preserved.
        /// - Throws: ``SerializationError`` if the data is malformed, or if a key or value is missing or does not fit its type.
        ///   `graph` is unchanged then.
        public func read<F: KeyedDeserializationFormat, Key: Hashable & LosslessStringConvertible, VertexValue, EdgeValue>(
            _ data: Data,
            using format: F,
            into graph: inout KeyedGraph<Key, VertexValue, EdgeValue>
        ) throws where F.G == KeyedGraph<Key, VertexValue, EdgeValue> {
            try format.deserialize(data, into: &graph)
        }

        /// Reads a graph with its keys and stored values from a serialized `String` into the given keyed graph.
        ///
        /// ```swift
        /// let routes = WeightedGraph<String, UInt> { ("SF", "LA", 380) }
        /// let text = try formatter.string(from: routes, using: .json())
        ///
        /// var restored = WeightedGraph<String, UInt>()
        /// try formatter.read(text, using: .json(), into: &restored)
        /// ```
        ///
        /// - Parameters:
        ///   - string: The serialized representation to read.
        ///   - format: The deserialization format describing how to parse `string`.
        ///   - graph: The graph to populate. Existing contents are preserved.
        /// - Throws: ``SerializationError`` if the string is malformed, or if a key or value is missing or does not fit its type.
        ///   `graph` is unchanged then.
        public func read<F: KeyedDeserializationFormat, Key: Hashable & LosslessStringConvertible, VertexValue, EdgeValue>(
            _ string: String,
            using format: F,
            into graph: inout KeyedGraph<Key, VertexValue, EdgeValue>
        ) throws where F.G == KeyedGraph<Key, VertexValue, EdgeValue> {
            try format.deserialize(Data(string.utf8), into: &graph)
        }

        /// Reads a graph and its properties from serialized `Data` into the given mutable graph.
        ///
        /// Pass the property types that were passed for writing. A property without a stored value keeps its default.
        ///
        /// - Parameters:
        ///   - data: The serialized representation to read.
        ///   - format: The deserialization format describing how to parse `data`.
        ///   - graph: The mutable graph to populate. Existing contents are preserved.
        ///   - vertexProperties: Array of vertex property types to restore.
        ///   - edgeProperties: Array of edge property types to restore.
        /// - Throws: ``SerializationError`` if the data is malformed, a value does not fit its property,
        ///   or the destination cannot retain all accepted edges.
        public func read<F: PropertyDeserializationFormat>(
            _ data: Data,
            using format: F,
            into graph: inout F.G,
            vertexProperties: [any GraphProperty.Type] = [],
            edgeProperties: [any GraphProperty.Type] = []
        ) throws {
            try format.deserialize(data, into: &graph, vertexProperties: vertexProperties, edgeProperties: edgeProperties)
        }

        /// Reads a graph and its properties from a serialized `String` into the given mutable graph.
        ///
        /// ```swift
        /// let text = try formatter.string(from: graph, using: .json(), vertexProperties: [Label.self], edgeProperties: [Weight.self])
        ///
        /// var restored = AdjacencyList()
        /// try formatter.read(text, using: .json(), into: &restored, vertexProperties: [Label.self], edgeProperties: [Weight.self])
        /// ```
        ///
        /// Pass the property types that were passed for writing. A property without a stored value keeps its default.
        ///
        /// - Parameters:
        ///   - string: The serialized representation to read.
        ///   - format: The deserialization format describing how to parse `string`.
        ///   - graph: The mutable graph to populate. Existing contents are preserved.
        ///   - vertexProperties: Array of vertex property types to restore.
        ///   - edgeProperties: Array of edge property types to restore.
        /// - Throws: ``SerializationError`` if the string is malformed, a value does not fit its property,
        ///   or the destination cannot retain all accepted edges.
        public func read<F: PropertyDeserializationFormat>(
            _ string: String,
            using format: F,
            into graph: inout F.G,
            vertexProperties: [any GraphProperty.Type] = [],
            edgeProperties: [any GraphProperty.Type] = []
        ) throws {
            try read(Data(string.utf8), using: format, into: &graph, vertexProperties: vertexProperties, edgeProperties: edgeProperties)
        }
    }
#endif
