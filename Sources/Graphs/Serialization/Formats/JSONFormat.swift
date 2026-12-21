#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    extension SerializationFormat {
        /// Creates a JSON format with the specified options.
        ///
        /// - Parameters:
        ///   - prettyPrint: Whether to format with indentation (default: true)
        ///   - includeMetadata: Whether to include metadata (default: true)
        ///   - directed: Whether to mark as directed (default: nil)
        /// - Returns: A configured JSON format serializer
        public static func json<G>(
            prettyPrint: Bool = true,
            includeMetadata: Bool = true,
            directed: Bool? = nil
        ) -> Self where Self == JSONFormat<G> {
            .init(
                prettyPrint: prettyPrint,
                includeMetadata: includeMetadata,
                directed: directed
            )
        }
    }

    /// A serialization format for JSON.
    ///
    /// This format represents graphs as JSON objects with vertices and edges arrays.
    public struct JSONFormat<G: VertexListGraph & EdgeListGraph & IncidenceGraph>: SerializationFormat where G.VertexDescriptor: SerializableDescriptor {
        private let prettyPrint: Bool
        private let includeMetadata: Bool
        private let directed: Bool?

        public init(
            prettyPrint: Bool = true,
            includeMetadata: Bool = true,
            directed: Bool? = nil
        ) {
            self.prettyPrint = prettyPrint
            self.includeMetadata = includeMetadata
            self.directed = directed
        }

        public func serialize(_ graph: G) throws -> Data {
            var result: [String: Any] = [:]

            if includeMetadata {
                if let directed {
                    result["directed"] = directed
                }
                result["vertexCount"] = graph.vertexCount
                result["edgeCount"] = graph.edgeCount
            }

            // Vertices
            var vertices: [[String: Any]] = []
            for vertex in graph.vertices() {
                let vertexDict: [String: Any] = ["id": vertex.serializedIdentifier]
                vertices.append(vertexDict)
            }
            result["vertices"] = vertices

            // Edges
            var edges: [[String: Any]] = []
            for edge in graph.edges() {
                guard let source = graph.source(of: edge),
                    let destination = graph.destination(of: edge)
                else {
                    throw SerializationError.missingDescriptorIdentifier
                }
                edges.append([
                    "source": source.serializedIdentifier,
                    "target": destination.serializedIdentifier,
                ])
            }
            result["edges"] = edges

            let jsonData = try JSONSerialization.data(
                withJSONObject: result,
                options: prettyPrint ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
            )
            return jsonData
        }
    }

    extension DeserializationFormat {
        /// Creates a JSON format for reading graphs back from JSON produced by ``SerializationFormat/json(prettyPrint:includeMetadata:directed:)``.
        ///
        /// - Returns: A JSON deserialization format targeting graph type `G`.
        public static func json<G>() -> Self where Self == JSONFormat<G> {
            .init()
        }
    }

    extension JSONFormat: DeserializationFormat where G: MutableGraph {
        /// Reconstructs a graph from JSON produced by ``serialize(_:)``.
        ///
        /// Reads the `vertices` and `edges` arrays, creating a vertex per `id` and an edge per
        /// `source`/`target` pair. Vertex ids serve only as a correspondence map; the reconstructed
        /// graph assigns its own descriptors. Properties, if present, are ignored. To restore them, use
        /// ``deserialize(_:into:vertexProperties:edgeProperties:)``.
        public func deserialize(_ data: Data, into graph: inout G) throws {
            try read(data, into: &graph, addedVertex: { _, _, _ in }, addedEdge: { _, _, _ in })
        }

        /// Adds the vertices and edges in `data`, handing over each JSON object after adding it.
        private func read(
            _ data: Data,
            into graph: inout G,
            addedVertex: (inout G, G.VertexDescriptor, [String: Any]) throws -> Void,
            addedEdge: (inout G, G.EdgeDescriptor, [String: Any]) throws -> Void
        ) throws {
            let object: Any
            do {
                object = try JSONSerialization.jsonObject(with: data)
            } catch {
                throw SerializationError.invalidFormat("not valid JSON: \(error)")
            }
            guard let root = object as? [String: Any] else {
                throw SerializationError.invalidFormat("expected a top-level JSON object")
            }

            func entries(_ name: String) throws -> [[String: Any]] {
                guard let value = root[name] else { return [] }
                guard let entries = value as? [[String: Any]] else {
                    throw SerializationError.invalidFormat("expected an array of objects for '\(name)'")
                }
                return entries
            }

            let vertices = try entries("vertices")
            let edges = try entries("edges")
            try validateVertexIDs(vertices.lazy.compactMap { $0["id"] as? String })
            var idMap: [String: G.VertexDescriptor] = [:]
            for vertex in vertices {
                guard let id = vertex["id"] as? String else {
                    throw SerializationError.invalidFormat("vertex entry missing string 'id'")
                }
                let descriptor = graph.addVertex()
                idMap[id] = descriptor
                try addedVertex(&graph, descriptor, vertex)
            }

            for edge in edges {
                guard let sourceId = edge["source"] as? String,
                    let targetId = edge["target"] as? String
                else {
                    throw SerializationError.invalidFormat("edge entry missing string 'source'/'target'")
                }
                guard let source = idMap[sourceId] else {
                    throw SerializationError.unknownVertexReference(sourceId)
                }
                guard let target = idMap[targetId] else {
                    throw SerializationError.unknownVertexReference(targetId)
                }
                if let descriptor = graph.addEdge(from: source, to: target) {
                    try addedEdge(&graph, descriptor, edge)
                }
            }
        }
    }

    extension JSONFormat: PropertyDeserializationFormat where G: MutableGraph & MutablePropertyGraph {
        /// Reconstructs a graph and its properties from JSON produced by ``serialize(_:vertexProperties:edgeProperties:)``.
        ///
        /// Values are decoded through `Codable`, so every type that can be written can be read back.
        public func deserialize(
            _ data: Data,
            into graph: inout G,
            vertexProperties: [any GraphProperty.Type],
            edgeProperties: [any GraphProperty.Type]
        ) throws {
            func properties(of element: [String: Any]) throws -> [String: SerializedValue] {
                guard let raw = element["properties"] else { return [:] }
                guard let values = raw as? [String: Any] else {
                    throw SerializationError.invalidFormat("expected an object for 'properties'")
                }
                return values.mapValues { .json($0) }
            }

            try read(
                data,
                into: &graph,
                addedVertex: { graph, vertex, element in
                    guard !vertexProperties.isEmpty else { return }
                    try graph[vertex].read(vertexProperties, from: properties(of: element))
                },
                addedEdge: { graph, edge, element in
                    guard !edgeProperties.isEmpty else { return }
                    try graph[edge].read(edgeProperties, from: properties(of: element))
                }
            )
        }
    }

    extension JSONFormat: PropertySerializationFormat where G: PropertyGraph, G: IncidenceGraph {
        public func serialize(
            _ graph: G,
            vertexProperties: [any GraphProperty.Type],
            edgeProperties: [any GraphProperty.Type]
        ) throws -> Data {
            var result: [String: Any] = [:]

            if includeMetadata {
                if let directed {
                    result["directed"] = directed
                }
                result["vertexCount"] = graph.vertexCount
                result["edgeCount"] = graph.edgeCount
            }

            // Vertices
            var vertices: [[String: Any]] = []
            for vertex in graph.vertices() {
                var vertexDict: [String: Any] = ["id": vertex.serializedIdentifier]

                let props = try extractVertexProperties(
                    from: graph,
                    vertex: vertex,
                    propertyTypes: vertexProperties
                )
                if !props.isEmpty {
                    vertexDict["properties"] = props
                }

                vertices.append(vertexDict)
            }
            result["vertices"] = vertices

            // Edges
            var edges: [[String: Any]] = []
            for edge in graph.edges() {
                guard let source = graph.source(of: edge),
                    let destination = graph.destination(of: edge)
                else {
                    throw SerializationError.missingDescriptorIdentifier
                }

                var edgeDict: [String: Any] = [
                    "source": source.serializedIdentifier,
                    "target": destination.serializedIdentifier,
                ]

                let props = try extractEdgeProperties(
                    from: graph,
                    edge: edge,
                    propertyTypes: edgeProperties
                )
                if !props.isEmpty {
                    edgeDict["properties"] = props
                }

                edges.append(edgeDict)
            }
            result["edges"] = edges

            let jsonData = try JSONSerialization.data(
                withJSONObject: result,
                options: prettyPrint ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
            )
            return jsonData
        }

        private func extractVertexProperties(
            from graph: G,
            vertex: G.VertexDescriptor,
            propertyTypes: [any GraphProperty.Type]
        ) throws -> [String: Any] {
            guard !propertyTypes.isEmpty else { return [:] }

            var result: [String: Any] = [:]
            let props = graph[vertex]

            for propertyType in propertyTypes {
                let name = propertyType.serializedName
                if let prop = propertyType as? any VertexProperty.Type {
                    result[name] = try Self.jsonValue(props[prop], of: propertyType)
                }
            }

            return result
        }

        private func extractEdgeProperties(
            from graph: G,
            edge: G.EdgeDescriptor,
            propertyTypes: [any GraphProperty.Type]
        ) throws -> [String: Any] {
            guard !propertyTypes.isEmpty else { return [:] }

            var result: [String: Any] = [:]
            let props = graph[edge]

            for propertyType in propertyTypes {
                let name = propertyType.serializedName
                if let prop = propertyType as? any EdgeProperty.Type {
                    result[name] = try Self.jsonValue(props[prop], of: propertyType)
                }
            }

            return result
        }

        /// `value` as an object for `JSONSerialization`, ready for the enclosing JSON document.
        ///
        /// `JSONSerialization` stops the process on values it cannot write, such as a struct or a NaN,
        /// so values outside the supported literals pass through `JSONEncoder`, which throws instead.
        ///
        /// - Throws: `SerializationError.unsupportedPropertyType` when the value is not `Encodable`, and
        ///   `SerializationError.encodingFailed` when encoding fails, as it does for NaN and infinite numbers.
        private static func jsonValue(_ value: Any, of property: any GraphProperty.Type) throws -> Any {
            // Check the concrete type before bridging. NSNumber casts can conflate booleans and integers.
            let valueType = type(of: value)
            if isJSONString(valueType), let string = value as? String { return string }
            if isIntegerOrBoolean(valueType) { return value }
            if let optionalType = valueType as? any OptionalValue.Type, isIntegerOrBoolean(optionalType.wrappedType),
                let optional = value as? any OptionalValue, let wrapped = optional.wrappedValue
            {
                return wrapped
            }
            guard let encodable = value as? any Encodable else {
                throw SerializationError.unsupportedPropertyType("\(property)")
            }
            do {
                let data = try JSONEncoder().encode(encodable)
                return try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
            } catch {
                throw SerializationError.encodingFailed(error)
            }
        }
    }

    // Floating-point values still need JSONEncoder's non-finite value checks.
    private func isIntegerOrBoolean(_ type: Any.Type) -> Bool {
        switch type {
            case is Int.Type, is UInt.Type, is Bool.Type,
                is Int8.Type, is Int16.Type, is Int32.Type, is Int64.Type,
                is UInt8.Type, is UInt16.Type, is UInt32.Type, is UInt64.Type:
                true
            default:
                false
        }
    }
#endif
