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
    /// The reader accepts UTF-8, UTF-16 and UTF-32. A byte order mark inside a string is part of its value.
    /// Values that the graph itself stores, such as the weights of a ``WeightedGraph``, are saved as `value`.
    public struct JSONFormat<G: VertexListGraph & EdgeListGraph & IncidenceGraph>: SerializationFormat, Sendable
    where G.VertexDescriptor: SerializableDescriptor {
        private let prettyPrint: Bool
        private let includeMetadata: Bool
        private let directed: Bool?

        /// Creates a JSON format.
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
            try render(graph, vertexValues: { _ in [:] }, edgeValues: { _ in [:] })
        }

        private func render(
            _ graph: G,
            vertexValues: (G.VertexDescriptor) throws -> [String: Any],
            edgeValues: (G.EdgeDescriptor) throws -> [String: Any]
        ) throws -> Data {
            var result: [String: Any] = [:]
            let stored = StoredValues(of: graph)

            // Vertices
            var vertices: [[String: Any]] = []
            var ids = SerializedVertexIDs()
            for vertex in graph.vertices() {
                var vertexDict: [String: Any] = ["id": try ids.declare(vertex)]

                let props = try vertexValues(vertex)
                if !props.isEmpty {
                    vertexDict["properties"] = props
                }
                if let value = stored.vertex?(vertex) {
                    vertexDict[storedValueName] = try Self.jsonValue(value, typeName: "\(type(of: value))")
                }

                vertices.append(vertexDict)
            }
            result["vertices"] = vertices

            // Edges
            var edges: [[String: Any]] = []
            for edge in graph.edges() {
                let endpoints = try ids.endpoints(of: edge, in: graph)

                var edgeDict: [String: Any] = [
                    "source": endpoints.source,
                    "target": endpoints.target,
                ]

                let props = try edgeValues(edge)
                if !props.isEmpty {
                    edgeDict["properties"] = props
                }
                if let value = stored.edge?(edge) {
                    edgeDict[storedValueName] = try Self.jsonValue(value, typeName: "\(type(of: value))")
                }

                edges.append(edgeDict)
            }
            result["edges"] = edges

            // Counting a filtered view separately can consume its only listing.
            if includeMetadata {
                if let directed {
                    result["directed"] = directed
                }
                result["vertexCount"] = vertices.count
                result["edgeCount"] = edges.count
            }

            return try JSONSerialization.data(
                withJSONObject: result,
                options: prettyPrint ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
            )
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
        @inlinable
        public func deserialize(_ data: Data, into graph: inout G) throws {
            try ParsedTopology(json: data).append(to: &graph)
        }

        /// Adds the vertices and edges in `data`, handing over each JSON object after adding it.
        private func read(
            _ data: Data,
            into graph: inout G,
            addedVertex: (inout G, G.VertexDescriptor, [String: Any]) throws -> Void,
            addedEdge: (inout G, G.EdgeDescriptor, [String: Any]) throws -> Void
        ) throws {
            let elements = try JSONElements(data)
            try appendGraph(
                vertices: elements.vertices,
                edges: elements.edges,
                to: &graph,
                vertexID: JSONElements.id,
                endpoints: JSONElements.endpoints,
                addedVertex: addedVertex,
                addedEdge: addedEdge
            )
        }
    }

    extension JSONFormat: KeyedDeserializationFormat {
        /// Reconstructs a ``KeyedGraph`` from JSON produced by ``serialize(_:)``.
        ///
        /// Each `id` becomes a key, and each `value` is decoded through `Codable`.
        public func deserialize<Key: Hashable & LosslessStringConvertible, VertexValue, EdgeValue>(
            _ data: Data,
            into graph: inout KeyedGraph<Key, VertexValue, EdgeValue>
        ) throws {
            let elements = try JSONElements(data)
            try graph.add(
                vertices: elements.vertices.map { vertex in
                    SerializedVertex(id: try JSONElements.id(of: vertex), value: vertex[storedValueName].map(SerializedValue.json))
                },
                edges: elements.edges.map { edge in
                    let (source, target) = try JSONElements.endpoints(of: edge)
                    return SerializedEdge(source: source, destination: target, value: edge[storedValueName].map(SerializedValue.json))
                }
            )
        }
    }

    extension ParsedTopology {
        @usableFromInline
        init(json data: Data) throws {
            let elements = try JSONElements(data)
            try self.init(vertices: elements.vertices, edges: elements.edges, vertexID: JSONElements.id, endpoints: JSONElements.endpoints)
        }
    }

    /// The vertex and edge objects of a JSON document.
    private struct JSONElements {
        let vertices: [[String: Any]]
        let edges: [[String: Any]]

        init(_ data: Data) throws {
            let document = try utf8Document(data)
            let object: Any
            do {
                object = try jsonObject(with: document)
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

            vertices = try entries("vertices")
            edges = try entries("edges")
        }

        static func id(of vertex: [String: Any]) throws -> String {
            guard let id = vertex["id"] as? String else {
                throw SerializationError.invalidFormat("vertex entry missing string 'id'")
            }
            return id
        }

        static func endpoints(of edge: [String: Any]) throws -> (source: String, target: String) {
            guard let source = edge["source"] as? String,
                let target = edge["target"] as? String
            else {
                throw SerializationError.invalidFormat("edge entry missing string 'source'/'target'")
            }
            return (source, target)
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

            let vertices = NamedProperties(vertexProperties) { $0 as? any VertexProperty.Type }
            let edges = NamedProperties(edgeProperties) { $0 as? any EdgeProperty.Type }
            try read(
                data,
                into: &graph,
                addedVertex: { graph, vertex, element in
                    guard !vertices.fields.isEmpty else { return }
                    let values = try properties(of: element)
                    guard !values.isEmpty else { return }
                    try graph.readVertexProperties(vertices.matches(in: values), for: vertex)
                },
                addedEdge: { graph, edge, element in
                    guard !edges.fields.isEmpty else { return }
                    let values = try properties(of: element)
                    guard !values.isEmpty else { return }
                    try graph.readEdgeProperties(edges.matches(in: values), for: edge)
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
            let vertices = try NamedProperties(vertexProperties, domain: "vertex") { $0 as? any VertexProperty.Type }
            let edges = try NamedProperties(edgeProperties, domain: "edge") { $0 as? any EdgeProperty.Type }
            return try render(
                graph,
                vertexValues: { vertex in
                    try vertices.values(from: graph[vertex]) { try Self.jsonValue($0[$1], typeName: "\($1)") }
                },
                edgeValues: { edge in
                    try edges.values(from: graph[edge]) { try Self.jsonValue($0[$1], typeName: "\($1)") }
                }
            )
        }
    }

    extension JSONFormat {

        /// `value` as an object for `JSONSerialization`, ready for the enclosing JSON document.
        ///
        /// `JSONSerialization` stops the process on values it cannot write, such as a struct or a NaN,
        /// so values outside the supported literals pass through `JSONEncoder`, which throws instead.
        ///
        /// - Throws: `SerializationError.unsupportedPropertyType` when the value is not `Encodable`, and
        ///   `SerializationError.encodingFailed` when encoding fails, as it does for NaN and infinite numbers.
        fileprivate static func jsonValue(_ value: Any, typeName: @autoclosure () -> String) throws -> Any {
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
                throw SerializationError.unsupportedPropertyType(typeName())
            }
            do {
                let data = try JSONEncoder().encode(encodable)
                return try jsonObject(with: data)
            } catch {
                throw SerializationError.encodingFailed(error)
            }
        }
    }

    /// Normalize UTF-16 and UTF-32 before protecting marks inside strings.
    /// Without a signature, the first ASCII character (including whitespace)
    /// tells us the code unit width and byte order from the surrounding zeros.
    private func utf8Document(_ data: Data) throws -> Data {
        guard data.count >= 4 else { return data }
        let start = data.startIndex
        let encoding: String.Encoding
        let width: Int
        let skip: Int
        switch (data[start], data[start + 1], data[start + 2], data[start + 3]) {
            case (0xFF, 0xFE, 0, 0): (encoding, width, skip) = (.utf32LittleEndian, 4, 4)
            case (0, 0, 0xFE, 0xFF): (encoding, width, skip) = (.utf32BigEndian, 4, 4)
            case (0xFF, 0xFE, _, _): (encoding, width, skip) = (.utf16LittleEndian, 2, 2)
            case (0xFE, 0xFF, _, _): (encoding, width, skip) = (.utf16BigEndian, 2, 2)
            case (_, 0, 0, 0): (encoding, width, skip) = (.utf32LittleEndian, 4, 0)
            case (0, 0, 0, _): (encoding, width, skip) = (.utf32BigEndian, 4, 0)
            case (_, 0, _, 0): (encoding, width, skip) = (.utf16LittleEndian, 2, 0)
            case (0, _, 0, _): (encoding, width, skip) = (.utf16BigEndian, 2, 0)
            default: return data
        }
        // Foundation can silently drop an incomplete trailing code unit.
        guard data.count.isMultiple(of: width), let text = String(data: data.dropFirst(skip), encoding: encoding) else {
            throw SerializationError.invalidFormat("Invalid JSON text in \(encoding)")
        }
        return Data(text.utf8)
    }

    /// Keep byte order marks in strings and the sign of floating-point zeros when parsing JSON.
    private func jsonObject(with data: Data) throws -> Any {
        let (text, token) = protectedJSON(data)
        let object = try JSONSerialization.jsonObject(with: text, options: .fragmentsAllowed)
        guard let standIn = token else { return object }

        func restore(_ text: String) -> String {
            text.replacingOccurrences(of: standIn, with: "\u{FEFF}", options: .literal)
        }
        func restore(_ object: Any) -> Any {
            switch object {
                case let text as String: restore(text)
                case let list as [Any]: list.map { restore($0) }
                case let members as [String: Any]:
                    Dictionary(members.map { (restore($0.key), restore($0.value)) }, uniquingKeysWith: { $1 })
                default: object
            }
        }
        return restore(object)
    }

    /// JSONSerialization drops a leading byte order mark in a string, and on Linux also one after an escape.
    /// It reads the spelling `-0` emitted by JSONEncoder as an integer, losing its sign. Give that number
    /// a decimal point in the same pass that protects marks. Leave ordinary documents in their original buffer.
    private func protectedJSON(_ data: Data) -> (Data, String?) {
        data.withUnsafeBytes { bytes in
            let mark: [UInt8] = [0xEF, 0xBB, 0xBF]
            var token: String?
            var text = Data()
            var start = data.startIndex
            var inString = false
            // A mark at the start of the file is not text.
            var index = bytes.starts(with: mark) ? mark.count : 0
            while index < bytes.count {
                let byte = bytes[index]
                var length = 1
                var isMark = false
                if byte == mark[0] {
                    isMark = bytes[index...].starts(with: mark)
                    length = isMark ? mark.count : 1
                } else if byte == UInt8(ascii: "\\") {
                    let escape = bytes[index...].prefix(6)
                    isMark = escape.dropFirst().first == UInt8(ascii: "u") && escape.dropFirst(2).map { $0 | 0x20 } == Array("feff".utf8)
                    length = isMark ? escape.count : 2
                } else if byte == UInt8(ascii: "\"") {
                    inString.toggle()
                } else if !inString, byte == UInt8(ascii: "-"), isNegativeZero(in: bytes, at: index) {
                    length = 2
                    let end = data.startIndex + index + length
                    text += data[start ..< end]
                    text.append(contentsOf: ".0".utf8)
                    start = end
                }
                if isMark {
                    // The bracket keeps a token from completing an unfinished escape.
                    let standIn = token ?? "<\(UUID().uuidString)>"
                    token = standIn
                    let offset = data.startIndex + index
                    text += data[start ..< offset]
                    text.append(contentsOf: standIn.utf8)
                    start = offset + length
                }
                index += length
            }
            guard start != data.startIndex else { return (data, nil) }
            text += data[start...]
            return (text, token)
        }
    }

    /// A minus sign followed by a single zero, outside an exponent.
    private func isNegativeZero(in bytes: UnsafeRawBufferPointer, at index: Int) -> Bool {
        guard index + 1 < bytes.count, bytes[index + 1] == UInt8(ascii: "0") else { return false }
        if index > 0, bytes[index - 1] == UInt8(ascii: "e") || bytes[index - 1] == UInt8(ascii: "E") { return false }
        if index + 2 == bytes.count { return true }
        switch bytes[index + 2] {
            case 9, 10, 13, 32, UInt8(ascii: ","), UInt8(ascii: "]"), UInt8(ascii: "}"): return true
            default: return false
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
