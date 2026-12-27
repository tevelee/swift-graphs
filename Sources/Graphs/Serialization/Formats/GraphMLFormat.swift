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
    /// The reader accepts a `graphml` root in the GraphML namespace or with no namespace.
    /// This format allows graphs to be represented in a standardized XML format,
    /// supporting complex graph structures and custom data. Values that the graph itself stores,
    /// such as the weights of a ``WeightedGraph``, are saved under a key named `value`.
    public struct GraphMLFormat<G: VertexListGraph & EdgeListGraph & IncidenceGraph>: SerializationFormat, Sendable
    where G.VertexDescriptor: SerializableDescriptor {
        private let directed: Bool
        private let includeSchema: Bool

        /// Creates a GraphML format.
        public init(
            directed: Bool = true,
            includeSchema: Bool = true
        ) {
            self.directed = directed
            self.includeSchema = includeSchema
        }

        public func serialize(_ graph: G) throws -> Data {
            var keys = GraphMLKeys()
            let stored = try storedData(StoredValues(of: graph), keys: &keys)
            return try render(graph, keys: keys, vertexData: stored.vertex, edgeData: stored.edge)
        }

        /// Writes the `<data>` elements of one vertex or edge.
        fileprivate typealias DataWriter<Element> = (Element, inout String) throws -> Void

        /// Writers for the values that `graph` itself stores, with their keys added to `keys`.
        private func storedData(
            _ stored: StoredValues<G>,
            keys: inout GraphMLKeys
        ) throws -> (vertex: DataWriter<G.VertexDescriptor>?, edge: DataWriter<G.EdgeDescriptor>?) {
            func writer<Element>(_ value: ((Element) -> Any)?, domain: String) throws -> DataWriter<Element>? {
                guard let value else { return nil }
                let key = try keys.add(storedValueName, domain: domain)
                return { try Self.appendData(value($0), key: key, to: &$1) }
            }
            return try (writer(stored.vertex, domain: "node"), writer(stored.edge, domain: "edge"))
        }

        /// Without a writer, vertices or edges are empty elements.
        private func render(
            _ graph: G,
            keys: GraphMLKeys,
            vertexData: DataWriter<G.VertexDescriptor>?,
            edgeData: DataWriter<G.EdgeDescriptor>?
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
            xml.append(keys.xml)

            let edgeDefaultValue = directed ? "directed" : "undirected"
            xml.append("  <graph edgedefault=\"\(edgeDefaultValue)\">\n")

            // Vertices
            var ids = SerializedVertexIDs()
            for vertex in graph.vertices() {
                let id = try escaped(ids.declare(vertex), inAttribute: true)
                xml.append("    <node id=\"\(id)\"")
                try Self.close("node", with: vertexData, of: vertex, in: &xml)
            }

            // Edges
            for edge in graph.edges() {
                let endpoints = try ids.endpoints(of: edge, in: graph)
                let sourceId = try escaped(endpoints.source, inAttribute: true)
                let targetId = try escaped(endpoints.target, inAttribute: true)
                xml.append("    <edge source=\"\(sourceId)\" target=\"\(targetId)\"")
                try Self.close("edge", with: edgeData, of: edge, in: &xml)
            }

            xml.append("  </graph>\n")
            xml.append("</graphml>")

            guard let data = xml.data(using: .utf8) else {
                throw SerializationError.encodingFailed(NSError(domain: "UTF8", code: -1))
            }
            return data
        }

        private static func close<Element>(
            _ tag: String,
            with data: DataWriter<Element>?,
            of element: Element,
            in xml: inout String
        ) throws {
            guard let data else { return xml.append("/>\n") }
            xml.append(">\n")
            try data(element, &xml)
            xml.append("    </\(tag)>\n")
        }

        private static func appendData(_ value: Any, key: String, to xml: inout String) throws {
            if let text = serializedText(of: value) {
                xml.append("      <data key=\"\(key)\">\(try escaped(text, inAttribute: false))</data>\n")
            }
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
        private(set) var hasRoot = false
        /// The first error in the XML itself.
        private(set) var syntaxError: (any Error)?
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
        private var restore: ((String) -> String)?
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
            if !hasRoot {
                hasRoot = true
                guard elementName == "graphml", Self.isGraphML(namespaceURI) else {
                    error = .invalidFormat("Expected a graphml root element in the GraphML namespace or with no namespace")
                    parser.delegate = nil
                    return
                }
            }
            var element = Element.other
            defer { if readsProperties { openElements.append(element) } }
            guard Self.isGraphML(namespaceURI) else { return }
            let attributeDict = restore.map { attributeDict.mapValues($0) } ?? attributeDict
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

        #if canImport(FoundationXML)
            func parser(_ parser: XMLParser, parseErrorOccurred parseError: any Error) {
                switch (parseError as NSError).code {
                    // In libxml2, these are warnings, namespace errors, validity errors, and a DTD that was not loaded.
                    // The XML is well formed in each case. If 64 is a real error, `parse()` returns `false`.
                    case 27, 64, 93, 97 ... 100, 102, 106, 107, 200 ..< 600, 1549: break
                    default:
                        syntaxError = parseError
                        // The parser repairs the damage and goes on. It reports nothing more without a delegate.
                        parser.delegate = nil
                }
            }
        #endif

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if dataKey != nil || openKey != nil { text += string }
        }

        func parser(_ parser: XMLParser, foundCDATA block: Data) {
            guard dataKey != nil || openKey != nil else { return }
            // XMLParser supplies UTF-8. String(bytes:encoding:) would strip a leading U+FEFF from this chunk.
            // swiftlint:disable:next optional_data_string_conversion
            text += String(decoding: block, as: UTF8.self)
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
                    openKey?.key.defaultValue = restore?(text) ?? text
                case "data":
                    guard let dataKey else { return }
                    let text = restore?(text) ?? text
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

        typealias Field<Property> = (property: Property, source: ValueSource)

        struct ValueSource {
            let id: String
            let rawName: String?
            let defaultValue: String?

            func value(in values: Values) -> SerializedValue? {
                let text = values[id] ?? rawName.flatMap { values[$0] } ?? defaultValue
                return text.map(SerializedValue.text)
            }
        }

        // A declared id, even in another domain, cannot double as a raw name.
        private func source(id: String, key: Key, allowingRawName: Bool = true) -> ValueSource {
            let rawName = allowingRawName && !declaredKeys.contains(key.name) ? key.name : nil
            return ValueSource(id: id, rawName: rawName, defaultValue: key.defaultValue)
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
                        fields.append((property, ValueSource(id: name, rawName: nil, defaultValue: nil)))
                    }
                    continue
                }
                let index = offsets[name, default: 0]
                guard index < matches.count else {
                    throw SerializationError.invalidFormat("Too many properties named '\(name)' for the declared GraphML keys")
                }
                if matches.count > 1 { offsets[name] = index + 1 }
                let (id, key) = matches[index]
                fields.append((property, source(id: id, key: key, allowingRawName: matches.count == 1)))
            }
            for (name, count) in offsets where declarations[name]?.count != count {
                throw SerializationError.invalidFormat("Request all GraphML keys named '\(name)' in declaration order")
            }
            return fields
        }

        /// Reads the values that the graph itself stored. Undeclared values are found under their raw name.
        func storedValues(keys: OrderedDictionary<String, Key>) throws -> (Values) -> SerializedValue? {
            let matches = keys.filter { $0.value.name == storedValueName }
            guard matches.count < 2 else {
                throw SerializationError.invalidFormat("Several GraphML keys are named '\(storedValueName)'")
            }
            if let (id, key) = matches.elements.first {
                return source(id: id, key: key).value(in:)
            }
            guard !declaredKeys.contains(storedValueName) else { return { _ in nil } }
            return ValueSource(id: storedValueName, rawName: nil, defaultValue: nil).value(in:)
        }
    }

    extension ParsedTopology {
        @usableFromInline
        init(graphML data: Data) throws {
            let document = try GraphMLParserDelegate.parse(data)
            try self.init(vertices: document.nodes, edges: document.edges, vertexID: { $0.id }, endpoints: { ($0.source, $0.target) })
        }
    }

    extension GraphMLParserDelegate {
        fileprivate static func parse(
            _ data: Data,
            readsNodeProperties: Bool = false,
            readsEdgeProperties: Bool = false
        ) throws -> GraphMLParserDelegate {
            let delegate = GraphMLParserDelegate(readsNodeProperties: readsNodeProperties, readsEdgeProperties: readsEdgeProperties)
            #if canImport(FoundationXML)
                // FoundationXML passes data to libxml2 in one piece, and libxml2 refuses more than 10 MB. It reads a stream in small pieces.
                let parser = XMLParser(stream: InputStream(data: data))
            #else
                let protected = GraphMLByteOrderMarks(data)
                delegate.restore = protected?.restore
                let parser = XMLParser(data: protected?.data ?? data)
            #endif
            parser.shouldProcessNamespaces = true
            parser.delegate = delegate
            #if canImport(FoundationXML)
                if let problem = FoundationXMLInput.problem(in: data) {
                    throw SerializationError.invalidFormat("unsupported GraphML: \(problem)")
                }
            #endif
            // FoundationXML also reports success for files that are empty, cut off or followed by more text.
            guard parser.parse(), delegate.hasRoot, delegate.syntaxError == nil else {
                let reason = (delegate.syntaxError ?? parser.parserError).map { "\($0)" } ?? "The file has no elements"
                throw SerializationError.invalidFormat("malformed GraphML: \(reason)")
            }

            if let error = delegate.error { throw error }

            return delegate
        }
    }

    extension GraphMLFormat: KeyedDeserializationFormat {
        /// Reconstructs a ``KeyedGraph`` from GraphML.
        ///
        /// Node ids become keys. For stored values, the reader first looks for data under the id whose `attr.name` is
        /// `value`. If that data is missing and no key declares `value` as its id, the reader accepts `<data key="value">`
        /// before using the declared default.
        ///
        /// GraphML stores text, so a value is readable when its type is `LosslessStringConvertible` or is coded as
        /// its description. Use ``JSONFormat`` for structured values.
        public func deserialize<Key: Hashable & LosslessStringConvertible, VertexValue, EdgeValue>(
            _ data: Data,
            into graph: inout KeyedGraph<Key, VertexValue, EdgeValue>
        ) throws {
            let document = try GraphMLParserDelegate.parse(
                data,
                readsNodeProperties: VertexValue.self != Void.self && VertexValue.self != NoValue.self,
                readsEdgeProperties: EdgeValue.self != Void.self && EdgeValue.self != NoValue.self
            )
            let vertexValue = try document.storedValues(keys: document.nodeKeys)
            let edgeValue = try document.storedValues(keys: document.edgeKeys)
            try graph.add(
                vertices: document.nodes.map { SerializedVertex(id: $0.id, value: vertexValue($0.values)) },
                edges: document.edges.map { SerializedEdge(source: $0.source, destination: $0.target, value: edgeValue($0.values)) }
            )
        }
    }

    extension GraphMLFormat: DeserializationFormat where G: MutableGraph {
        /// Reconstructs a graph from GraphML produced by ``serialize(_:)``.
        ///
        /// Reads `<node id="…"/>` and `<edge source="…" target="…"/>` elements. Node ids serve only
        /// as a correspondence map; the reconstructed graph assigns its own descriptors. `<data>`
        /// property values are ignored. To restore them, use ``deserialize(_:into:vertexProperties:edgeProperties:)``.
        ///
        /// An undirected edge is added once, from its `source` to its `target`. Use `undirected()` on the graph to follow
        /// it both ways.
        @inlinable
        public func deserialize(_ data: Data, into graph: inout G) throws {
            try ParsedTopology(graphML: data).append(to: &graph)
        }

        private func add(
            _ delegate: GraphMLParserDelegate,
            to graph: inout G,
            addedVertex: (inout G, G.VertexDescriptor, GraphMLParserDelegate.Values) throws -> Void,
            addedEdge: (inout G, G.EdgeDescriptor, GraphMLParserDelegate.Values) throws -> Void
        ) throws {
            try appendGraph(
                vertices: delegate.nodes,
                edges: delegate.edges,
                to: &graph,
                vertexID: { $0.id },
                endpoints: { ($0.source, $0.target) },
                addedVertex: { try addedVertex(&$0, $1, $2.values) },
                addedEdge: { try addedEdge(&$0, $1, $2.values) }
            )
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
            let document = try GraphMLParserDelegate.parse(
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
                    let matches = nodes.lazy.compactMap { field in
                        field.source.value(in: values).map { (field.property, $0) }
                    }
                    try graph.readVertexProperties(matches, for: vertex)
                },
                addedEdge: { graph, edge, values in
                    let matches = edges.lazy.compactMap { field in
                        field.source.value(in: values).map { (field.property, $0) }
                    }
                    try graph.readEdgeProperties(matches, for: edge)
                }
            )
        }
    }

    extension GraphMLFormat: PropertySerializationFormat where G: PropertyGraph, G: IncidenceGraph {
        /// Writes a separate key for each property that applies to the selected domain.
        /// Read properties sharing a name in the order they were written. A graph
        /// that stores vertex or edge values reserves `value` in that domain.
        public func serialize(
            _ graph: G,
            vertexProperties: [any GraphProperty.Type],
            edgeProperties: [any GraphProperty.Type]
        ) throws -> Data {
            var keys = GraphMLKeys()
            let values = StoredValues(of: graph)
            let vertexKeys = try keys.add(vertexProperties, domain: "node", reservesValue: values.vertex != nil) { $0 as? any VertexProperty.Type }
            let edgeKeys = try keys.add(edgeProperties, domain: "edge", reservesValue: values.edge != nil) { $0 as? any EdgeProperty.Type }
            let stored = try storedData(values, keys: &keys)
            return try render(
                graph,
                keys: keys,
                vertexData: { vertex, xml in
                    if !vertexKeys.isEmpty {
                        let properties = graph[vertex]
                        for (id, property) in vertexKeys { try Self.appendData(properties[property], key: id, to: &xml) }
                    }
                    try stored.vertex?(vertex, &xml)
                },
                edgeData: { edge, xml in
                    if !edgeKeys.isEmpty {
                        let properties = graph[edge]
                        for (id, property) in edgeKeys { try Self.appendData(properties[property], key: id, to: &xml) }
                    }
                    try stored.edge?(edge, &xml)
                }
            )
        }
    }

    /// `text` escaped for XML. In attributes, tabs and line breaks are written as character
    /// references, because an XML parser turns literal ones into spaces.
    ///
    /// - Throws: `SerializationError.encodingFailed` for control characters that XML 1.0 cannot represent.
    private func escaped(_ text: String, inAttribute: Bool) throws -> String {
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

    /// The `<key>` elements of a document being written.
    private struct GraphMLKeys {
        private(set) var xml = ""
        // GraphML key ids are unique in a document, so all domains share the numbering.
        private var count = 0

        mutating func add(_ name: String, domain: String) throws -> String {
            let id = "d\(count)"
            count += 1
            let name = try escaped(name, inAttribute: true)
            xml.append("  <key id=\"\(id)\" for=\"\(domain)\" attr.name=\"\(name)\" attr.type=\"string\"/>\n")
            return id
        }

        // Keep declaration order and numbering even for properties outside the domain.
        mutating func add<Property>(
            _ types: [any GraphProperty.Type],
            domain: String,
            reservesValue: Bool,
            select: (any GraphProperty.Type) -> Property?
        ) throws -> [(String, Property)] {
            var keys: [(String, Property)] = []
            for type in types {
                guard let property = select(type) else {
                    count += 1
                    continue
                }
                let name = type.serializedName
                if reservesValue, name == storedValueName {
                    throw SerializationError.invalidFormat("duplicate \(domain) property name '\(name)'")
                }
                let id = try add(name, domain: domain)
                keys.append((id, property))
            }
            return keys
        }
    }
#endif
