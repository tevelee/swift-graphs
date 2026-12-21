#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import OrderedCollections
    #if canImport(FoundationXML)
        import FoundationXML
    #endif

    extension SerializationFormat {
        /// Creates a GraphML format with the specified options.
        ///
        /// - Parameters:
        ///   - directed: Whether the graph is directed (default: true)
        ///   - includeSchema: Whether to include XML schema (default: true)
        /// - Returns: A configured GraphML format serializer
        public static func graphML<G>(
            directed: Bool = true,
            includeSchema: Bool = true
        ) -> Self where Self == GraphMLFormat<G> {
            .init(
                directed: directed,
                includeSchema: includeSchema
            )
        }
    }

    /// A serialization format for GraphML (XML-based).
    ///
    /// This format allows graphs to be represented in a standardized XML format,
    /// supporting complex graph structures and custom data.
    public struct GraphMLFormat<G: VertexListGraph & EdgeListGraph & IncidenceGraph>: SerializationFormat where G.VertexDescriptor: SerializableDescriptor {
        private let directed: Bool
        private let includeSchema: Bool

        public init(
            directed: Bool = true,
            includeSchema: Bool = true
        ) {
            self.directed = directed
            self.includeSchema = includeSchema
        }

        public func serialize(_ graph: G) throws -> Data {
            var xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"

            if includeSchema {
                xml.append(
                    "<graphml xmlns=\"http://graphml.graphdrawing.org/xmlns\" xmlns:xsi=\"http://www.w3.org/2001/XMLSchema-instance\" xsi:schemaLocation=\"http://graphml.graphdrawing.org/xmlns http://graphml.graphdrawing.org/xmlns/1.0/graphml.xsd\">\n"
                )
            } else {
                xml.append("<graphml>\n")
            }

            let edgeDefaultValue = directed ? "directed" : "undirected"
            xml.append("  <graph edgedefault=\"\(edgeDefaultValue)\">\n")

            // Vertices
            for vertex in graph.vertices() {
                let id = try Self.escaped(vertex.serializedIdentifier, inAttribute: true)
                xml.append("    <node id=\"\(id)\"/>\n")
            }

            // Edges
            for edge in graph.edges() {
                guard let source = graph.source(of: edge),
                    let destination = graph.destination(of: edge)
                else {
                    throw SerializationError.missingDescriptorIdentifier
                }
                let sourceId = try Self.escaped(source.serializedIdentifier, inAttribute: true)
                let targetId = try Self.escaped(destination.serializedIdentifier, inAttribute: true)
                xml.append("    <edge source=\"\(sourceId)\" target=\"\(targetId)\"/>\n")
            }

            xml.append("  </graph>\n")
            xml.append("</graphml>")

            guard let data = xml.data(using: .utf8) else {
                throw SerializationError.encodingFailed(NSError(domain: "UTF8", code: -1))
            }
            return data
        }

        /// `text` escaped for XML. In attributes, tabs and line breaks are written as character
        /// references, because an XML parser turns literal ones into spaces.
        ///
        /// - Throws: `SerializationError.encodingFailed` for control characters that XML 1.0 cannot represent.
        static func escaped(_ text: String, inAttribute: Bool) throws -> String {
            var result = ""
            for scalar in text.unicodeScalars {
                switch scalar {
                    case "&": result += "&amp;"
                    case "<": result += "&lt;"
                    case ">": result += "&gt;"
                    case "\"": result += "&quot;"
                    case "'": result += "&apos;"
                    case "\r": result += "&#13;"
                    case "\n" where inAttribute: result += "&#10;"
                    case "\t" where inAttribute: result += "&#9;"
                    case "\n", "\t": result.unicodeScalars.append(scalar)
                    case _ where scalar.value < 0x20 || scalar.value == 0xFFFE || scalar.value == 0xFFFF:
                        let code = String(scalar.value, radix: 16, uppercase: true)
                        let reason = "XML 1.0 cannot represent U+\(String(repeating: "0", count: max(0, 4 - code.count)))\(code)"
                        throw SerializationError.encodingFailed(NSError(domain: "XML", code: -1, userInfo: [NSLocalizedDescriptionKey: reason]))
                    default: result.unicodeScalars.append(scalar)
                }
            }
            return result
        }
    }

    extension DeserializationFormat {
        /// Creates a GraphML format for reading graphs back from GraphML XML.
        ///
        /// - Returns: A GraphML deserialization format targeting graph type `G`.
        public static func graphML<G>() -> Self where Self == GraphMLFormat<G> {
            .init()
        }
    }

    /// Collects the elements of a GraphML document in document order.
    private final class GraphMLParserDelegate: NSObject, XMLParserDelegate {
        /// The `<data>` values of a node or an edge, by key id.
        typealias Values = [String: String]

        /// What a `<key>` element declares about the `<data>` elements that refer to it.
        struct Key {
            var name: String
            var defaultValue: String?
        }

        private enum Element {
            case node(Int)
            case edge(Int)
            case other
        }

        private(set) var error: SerializationError?
        var nodes: [(id: String, values: Values)] = []
        var edges: [(source: String, target: String, values: Values)] = []

        /// Keys are stored per kind of element, because files can number node keys and edge keys separately.
        private var declaredKeys: Set<String> = []
        var nodeKeys: OrderedDictionary<String, Key> = [:]
        var edgeKeys: OrderedDictionary<String, Key> = [:]

        /// Only the immediate parent owns a data element. A node can also contain ports and nested graphs.
        private var openElements: [Element] = []
        private var dataKey: String?
        private var openKey: (id: String, domain: String, key: Key)?
        private var text = ""
        private let readsNodeProperties: Bool
        private let readsEdgeProperties: Bool
        private var readsProperties: Bool { readsNodeProperties || readsEdgeProperties }

        init(readsNodeProperties: Bool, readsEdgeProperties: Bool) {
            self.readsNodeProperties = readsNodeProperties
            self.readsEdgeProperties = readsEdgeProperties
        }

        // The writer also supports GraphML without a namespace.
        private static func isGraphML(_ namespace: String?) -> Bool {
            (namespace ?? "").isEmpty || namespace == "http://graphml.graphdrawing.org/xmlns"
        }

        func parser(
            _ parser: XMLParser,
            didStartElement elementName: String,
            namespaceURI: String?,
            qualifiedName qName: String?,
            attributes attributeDict: [String: String]
        ) {
            var element = Element.other
            defer { if readsProperties { openElements.append(element) } }
            guard Self.isGraphML(namespaceURI) else { return }
            switch elementName {
                case "node":
                    guard let id = attributeDict["id"] else {
                        error = .invalidFormat("GraphML node missing 'id'")
                        return
                    }
                    if readsNodeProperties { element = .node(nodes.count) }
                    nodes.append((id, [:]))
                case "edge":
                    guard let source = attributeDict["source"], let target = attributeDict["target"] else {
                        error = .invalidFormat("GraphML edge missing 'source' or 'target'")
                        return
                    }
                    if readsEdgeProperties { element = .edge(edges.count) }
                    edges.append((source, target, [:]))
                case "key" where readsProperties:
                    if let id = attributeDict["id"] {
                        openKey = (id, attributeDict["for"] ?? "all", Key(name: attributeDict["attr.name"] ?? id))
                    }
                case "data" where readsProperties:
                    if case .other = openElements.last { return }
                    dataKey = attributeDict["key"]
                    text = ""
                case "default" where readsProperties:
                    text = ""
                default:
                    break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if dataKey != nil || openKey != nil { text += string }
        }

        func parser(_ parser: XMLParser, foundCDATA block: Data) {
            if dataKey != nil || openKey != nil { text += String(data: block, encoding: .utf8) ?? "" }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            guard readsProperties else { return }
            _ = openElements.popLast()
            guard Self.isGraphML(namespaceURI) else { return }
            switch elementName {
                case "key":
                    guard let (id, domain, key) = openKey else { return }
                    // Even an unrequested domain can shadow a raw property name.
                    declaredKeys.insert(id)
                    if readsNodeProperties, domain == "all" || domain == "node" { nodeKeys[id] = key }
                    if readsEdgeProperties, domain == "all" || domain == "edge" { edgeKeys[id] = key }
                    openKey = nil
                case "default":
                    openKey?.key.defaultValue = text
                case "data":
                    guard let dataKey else { return }
                    switch openElements.last {
                        case .node(let index): nodes[index].values[dataKey] = text
                        case .edge(let index): edges[index].values[dataKey] = text
                        case .other, nil: break
                    }
                    self.dataKey = nil
                default:
                    break
            }
        }

        struct Field<Property> {
            let property: Property
            let id: String
            let rawName: String?
            let defaultValue: String?

            func value(in values: Values) -> SerializedValue? {
                let text = values[id] ?? rawName.flatMap { values[$0] } ?? defaultValue
                return text.map(SerializedValue.text)
            }
        }

        // Match after parsing so late declarations work. Repeated names follow
        // declaration order, independent of data order and missing values.
        func fields<Property>(
            for types: [any GraphProperty.Type],
            keys: OrderedDictionary<String, Key>,
            select: (any GraphProperty.Type) -> Property?
        ) throws -> [Field<Property>] {
            guard !types.isEmpty else { return [] }
            let declarations = Dictionary(grouping: keys, by: { $0.value.name })
            var offsets: [String: Int] = [:]
            var fields: [Field<Property>] = []
            for type in types {
                guard let property = select(type) else { continue }
                let name = type.serializedName
                guard let matches = declarations[name] else {
                    // Some files use raw property names without key declarations.
                    if !declaredKeys.contains(name) {
                        fields.append(Field(property: property, id: name, rawName: nil, defaultValue: nil))
                    }
                    continue
                }
                let index = offsets[name, default: 0]
                guard index < matches.count else {
                    throw SerializationError.invalidFormat("Too many properties named '\(name)' for the declared GraphML keys")
                }
                if matches.count > 1 { offsets[name] = index + 1 }
                let (id, key) = matches[index]
                let rawName = matches.count == 1 && !declaredKeys.contains(name) ? name : nil
                fields.append(Field(property: property, id: id, rawName: rawName, defaultValue: key.defaultValue))
            }
            for (name, count) in offsets where declarations[name]?.count != count {
                throw SerializationError.invalidFormat("Request all GraphML keys named '\(name)' in declaration order")
            }
            return fields
        }
    }

    extension GraphMLFormat: DeserializationFormat where G: MutableGraph {
        /// Reconstructs a graph from GraphML produced by ``serialize(_:)``.
        ///
        /// Reads `<node id="…"/>` and `<edge source="…" target="…"/>` elements. Node ids serve only
        /// as a correspondence map; the reconstructed graph assigns its own descriptors. `<data>`
        /// property values are ignored. To restore them, use ``deserialize(_:into:vertexProperties:edgeProperties:)``.
        public func deserialize(_ data: Data, into graph: inout G) throws {
            try add(parse(data), to: &graph)
        }

        private func parse(_ data: Data, readsNodeProperties: Bool = false, readsEdgeProperties: Bool = false) throws -> GraphMLParserDelegate {
            let parser = XMLParser(data: data)
            let delegate = GraphMLParserDelegate(readsNodeProperties: readsNodeProperties, readsEdgeProperties: readsEdgeProperties)
            parser.shouldProcessNamespaces = true
            parser.delegate = delegate
            guard parser.parse() else {
                let reason = parser.parserError.map { "\($0)" } ?? "unknown error"
                throw SerializationError.invalidFormat("malformed GraphML: \(reason)")
            }

            if let error = delegate.error { throw error }

            try validateVertexIDs(delegate.nodes.lazy.map(\.id))
            return delegate
        }

        private func add(
            _ delegate: GraphMLParserDelegate,
            to graph: inout G,
            addedVertex: (inout G, G.VertexDescriptor, GraphMLParserDelegate.Values) throws -> Void = { _, _, _ in },
            addedEdge: (inout G, G.EdgeDescriptor, GraphMLParserDelegate.Values) throws -> Void = { _, _, _ in }
        ) throws {
            var idMap: [String: G.VertexDescriptor] = [:]
            idMap.reserveCapacity(delegate.nodes.count)
            for node in delegate.nodes {
                let vertex = graph.addVertex()
                idMap[node.id] = vertex
                try addedVertex(&graph, vertex, node.values)
            }
            for edge in delegate.edges {
                guard let source = idMap[edge.source] else {
                    throw SerializationError.unknownVertexReference(edge.source)
                }
                guard let target = idMap[edge.target] else {
                    throw SerializationError.unknownVertexReference(edge.target)
                }
                if let descriptor = graph.addEdge(from: source, to: target) {
                    try addedEdge(&graph, descriptor, edge.values)
                }
            }
        }
    }

    extension GraphMLFormat: PropertyDeserializationFormat where G: MutableGraph & MutablePropertyGraph {
        /// Reconstructs a graph and its properties from GraphML.
        ///
        /// Besides the output of ``serialize(_:vertexProperties:edgeProperties:)`` this reads files from other tools, including
        /// the default values that their keys declare. A property is matched to a key by its `attr.name`.
        ///
        /// If several keys in one domain share a name, request all of them in declaration order
        /// or omit that name. A partial selection throws before adding vertices.
        ///
        /// GraphML stores text, so a value is readable when its type is `LosslessStringConvertible` or is coded as its
        /// description, like `UUID`. Use ``JSONFormat`` for structured values.
        public func deserialize(
            _ data: Data,
            into graph: inout G,
            vertexProperties: [any GraphProperty.Type],
            edgeProperties: [any GraphProperty.Type]
        ) throws {
            let document = try parse(
                data,
                readsNodeProperties: !vertexProperties.isEmpty,
                readsEdgeProperties: !edgeProperties.isEmpty
            )
            let nodes = try document.fields(for: vertexProperties, keys: document.nodeKeys) { $0 as? any VertexProperty.Type }
            let edges = try document.fields(for: edgeProperties, keys: document.edgeKeys) { $0 as? any EdgeProperty.Type }
            try add(
                document,
                to: &graph,
                addedVertex: { graph, vertex, values in
                    for field in nodes {
                        if let value = field.value(in: values) { try graph[vertex].read(field.property, from: value) }
                    }
                },
                addedEdge: { graph, edge, values in
                    for field in edges {
                        if let value = field.value(in: values) { try graph[edge].read(field.property, from: value) }
                    }
                }
            )
        }
    }

    extension GraphMLFormat: PropertySerializationFormat where G: PropertyGraph, G: IncidenceGraph {
        public func serialize(
            _ graph: G,
            vertexProperties: [any GraphProperty.Type],
            edgeProperties: [any GraphProperty.Type]
        ) throws -> Data {
            var xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"

            if includeSchema {
                xml.append(
                    "<graphml xmlns=\"http://graphml.graphdrawing.org/xmlns\" xmlns:xsi=\"http://www.w3.org/2001/XMLSchema-instance\" xsi:schemaLocation=\"http://graphml.graphdrawing.org/xmlns http://graphml.graphdrawing.org/xmlns/1.0/graphml.xsd\">\n"
                )
            } else {
                xml.append("<graphml>\n")
            }

            // Keys come before the graph, as the GraphML schema requires.
            // GraphML key ids are unique in a document, so edge keys continue after the vertex keys.
            let vertexPropertyKeys = generatePropertyKeys(for: vertexProperties, startingAt: 0)
            let edgePropertyKeys = generatePropertyKeys(for: edgeProperties, startingAt: vertexProperties.count)

            for (keyId, name) in vertexPropertyKeys {
                xml.append("  <key id=\"\(keyId)\" for=\"node\" attr.name=\"\(try Self.escaped(name, inAttribute: true))\" attr.type=\"string\"/>\n")
            }

            for (keyId, name) in edgePropertyKeys {
                xml.append("  <key id=\"\(keyId)\" for=\"edge\" attr.name=\"\(try Self.escaped(name, inAttribute: true))\" attr.type=\"string\"/>\n")
            }

            let edgeDefaultValue = directed ? "directed" : "undirected"
            xml.append("  <graph edgedefault=\"\(edgeDefaultValue)\">\n")

            // Vertices
            for vertex in graph.vertices() {
                let id = try Self.escaped(vertex.serializedIdentifier, inAttribute: true)
                xml.append("    <node id=\"\(id)\">\n")
                let props = extractVertexProperties(
                    from: graph,
                    vertex: vertex,
                    propertyTypes: vertexProperties
                )
                for (keyId, name) in vertexPropertyKeys {
                    if let value = props[name] {
                        xml.append("      <data key=\"\(keyId)\">\(try Self.escaped(value, inAttribute: false))</data>\n")
                    }
                }
                xml.append("    </node>\n")
            }

            // Edges
            for edge in graph.edges() {
                guard let source = graph.source(of: edge),
                    let destination = graph.destination(of: edge)
                else {
                    throw SerializationError.missingDescriptorIdentifier
                }

                let sourceId = try Self.escaped(source.serializedIdentifier, inAttribute: true)
                let targetId = try Self.escaped(destination.serializedIdentifier, inAttribute: true)
                xml.append("    <edge source=\"\(sourceId)\" target=\"\(targetId)\">\n")
                let props = extractEdgeProperties(
                    from: graph,
                    edge: edge,
                    propertyTypes: edgeProperties
                )
                for (keyId, name) in edgePropertyKeys {
                    if let value = props[name] {
                        xml.append("      <data key=\"\(keyId)\">\(try Self.escaped(value, inAttribute: false))</data>\n")
                    }
                }
                xml.append("    </edge>\n")
            }

            xml.append("  </graph>\n")
            xml.append("</graphml>")

            guard let data = xml.data(using: .utf8) else {
                throw SerializationError.encodingFailed(NSError(domain: "UTF8", code: -1))
            }
            return data
        }

        private func generatePropertyKeys(
            for propertyTypes: [any GraphProperty.Type],
            startingAt firstIndex: Int
        ) -> [(key: String, value: String)] {
            var keys: [(String, String)] = []
            for (index, propertyType) in propertyTypes.enumerated() {
                let name = propertyType.serializedName
                keys.append(("d\(firstIndex + index)", name))
            }
            return keys
        }

        private func extractVertexProperties(
            from graph: G,
            vertex: G.VertexDescriptor,
            propertyTypes: [any GraphProperty.Type]
        ) -> [String: String] {
            guard !propertyTypes.isEmpty else { return [:] }

            var result: [String: String] = [:]
            let props = graph[vertex]

            for propertyType in propertyTypes {
                let name = propertyType.serializedName
                if let prop = propertyType as? any VertexProperty.Type {
                    result[name] = serializedText(of: props[prop])
                }
            }

            return result
        }

        private func extractEdgeProperties(
            from graph: G,
            edge: G.EdgeDescriptor,
            propertyTypes: [any GraphProperty.Type]
        ) -> [String: String] {
            guard !propertyTypes.isEmpty else { return [:] }

            var result: [String: String] = [:]
            let props = graph[edge]

            for propertyType in propertyTypes {
                let name = propertyType.serializedName
                if let prop = propertyType as? any EdgeProperty.Type {
                    result[name] = serializedText(of: props[prop])
                }
            }

            return result
        }
    }
#endif
