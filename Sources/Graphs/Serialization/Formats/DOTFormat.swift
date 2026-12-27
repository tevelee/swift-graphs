#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    extension SerializationFormat {
        /// Creates a DOT (Graphviz) format with the specified options.
        ///
        /// - Parameters:
        ///   - directed: Whether the graph is directed (default: true)
        ///   - graphName: The name of the graph (default: "G")
        ///   - strict: When true, throw if the file would merge edges with the same endpoints. Defaults to false.
        ///   - graphAttributes: Custom graph-level attributes (default: empty)
        ///   - defaultNodeAttributes: Default node attributes (default: empty)
        ///   - defaultEdgeAttributes: Default edge attributes (default: empty)
        /// - Returns: A configured DOT format serializer
        public static func dot<G>(
            directed: Bool = true,
            graphName: String = "G",
            strict: Bool = false,
            graphAttributes: [String: String] = [:],
            defaultNodeAttributes: [String: String] = [:],
            defaultEdgeAttributes: [String: String] = [:]
        ) -> Self where Self == DOTFormat<G> {
            .init(
                directed: directed,
                graphName: graphName,
                strict: strict,
                graphAttributes: graphAttributes,
                defaultNodeAttributes: defaultNodeAttributes,
                defaultEdgeAttributes: defaultEdgeAttributes
            )
        }
    }

    /// A serialization format for Graphviz DOT files.
    ///
    /// The default format preserves parallel edges. With `strict: true`, writing throws
    /// ``SerializationError/invalidFormat(_:)`` if two edges would become one. A strict undirected
    /// file treats `A -- B` and `B -- A` as the same edge. A strict directed file keeps opposite edges distinct.
    /// Strict mode tracks one pair of identifiers per edge during the same pass that writes the edges.
    ///
    /// Graphs that store vertex or edge values reserve the `value` attribute on those nodes or edges.
    /// Supplying it as a default or per-item attribute there throws ``SerializationError/invalidFormat(_:)``.
    /// For example, a ``WeightedGraph`` can use `value` on nodes but reserves it for edge weights.
    ///
    /// Example usage:
    /// ```swift
    /// let formatter = GraphFormatter()
    /// let dotString = try formatter.string(
    ///     from: graph,
    ///     using: .dot(directed: true, graphName: "MyGraph"),
    ///     vertexProperties: [Label.self],
    ///     edgeProperties: [Weight.self]
    /// )
    /// ```
    public struct DOTFormat<G: VertexListGraph & EdgeListGraph & IncidenceGraph>: SerializationFormat where G.VertexDescriptor: SerializableDescriptor {
        private let directed: Bool
        private let graphName: String
        private let strict: Bool
        private let graphAttributes: [String: String]
        private let defaultNodeAttributes: [String: String]
        private let defaultEdgeAttributes: [String: String]

        /// Creates a DOT format.
        public init(
            directed: Bool = true,
            graphName: String = "G",
            strict: Bool = false,
            graphAttributes: [String: String] = [:],
            defaultNodeAttributes: [String: String] = [:],
            defaultEdgeAttributes: [String: String] = [:]
        ) {
            self.directed = directed
            self.graphName = graphName
            self.strict = strict
            self.graphAttributes = graphAttributes
            self.defaultNodeAttributes = defaultNodeAttributes
            self.defaultEdgeAttributes = defaultEdgeAttributes
        }

        private var vertexStyle: ((G.VertexDescriptor) -> [String: String])?
        private var edgeStyle: ((G.EdgeDescriptor) -> [String: String])?

        /// Supplies per-node DOT attributes. Later attributes override properties and earlier styles.
        /// Use `label` to display a stored vertex value. Its `value` attribute is reserved.
        public func nodeAttributes(_ attributes: @escaping (G.VertexDescriptor) -> [String: String]) -> Self {
            var copy = self
            copy.vertexStyle = { [vertexStyle] vertex in
                (vertexStyle?(vertex) ?? [:]).merging(attributes(vertex)) { _, value in value }
            }
            return copy
        }

        /// Supplies per-edge DOT attributes using the original descriptors. Values are escaped by the formatter.
        /// Use `label` to display a stored edge value. Its `value` attribute is reserved.
        public func edgeAttributes(_ attributes: @escaping (G.EdgeDescriptor) -> [String: String]) -> Self {
            var copy = self
            copy.edgeStyle = { [edgeStyle] edge in
                (edgeStyle?(edge) ?? [:]).merging(attributes(edge)) { _, value in value }
            }
            return copy
        }

        public func serialize(_ graph: G) throws -> Data {
            try render(graph, vertexValues: { _ in [:] }, edgeValues: { _ in [:] })
        }

        private func validate(_ attributes: [String: String], reservesValue: Bool, domain: String) throws {
            if reservesValue, attributes[storedValueName] != nil {
                throw SerializationError.invalidFormat("DOT attribute '\(storedValueName)' is reserved for stored \(domain) values")
            }
        }

        private func render(
            _ graph: G,
            vertexValues: (G.VertexDescriptor) -> [String: String],
            edgeValues: (G.EdgeDescriptor) -> [String: String]
        ) throws -> Data {
            var lines: [String] = []
            let stored = StoredValues(of: graph)

            // A missing optional value would otherwise inherit the DOT default.
            try validate(defaultNodeAttributes, reservesValue: stored.vertex != nil, domain: "vertex")
            try validate(defaultEdgeAttributes, reservesValue: stored.edge != nil, domain: "edge")

            // Graph declaration
            let strictKeyword = strict ? "strict " : ""
            let graphType = directed ? "digraph" : "graph"
            let edgeOp = directed ? "->" : "--"
            lines.append("\(strictKeyword)\(graphType) \(Self.identifier(graphName)) {")

            // Graph attributes
            if !graphAttributes.isEmpty {
                let attrs = formatAttributes(graphAttributes)
                lines.append("  graph [\(attrs)];")
            }

            // Default node attributes
            if !defaultNodeAttributes.isEmpty {
                let attrs = formatAttributes(defaultNodeAttributes)
                lines.append("  node [\(attrs)];")
            }

            // Default edge attributes
            if !defaultEdgeAttributes.isEmpty {
                let attrs = formatAttributes(defaultEdgeAttributes)
                lines.append("  edge [\(attrs)];")
            }

            // Vertices
            var ids = SerializedVertexIDs()
            for vertex in graph.vertices() {
                let id = try Self.identifier(ids.declare(vertex))
                var attributes = vertexValues(vertex)
                if let value = stored.vertex?(vertex) { attributes[storedValueName] = serializedText(of: value) }
                if let style = vertexStyle?(vertex) {
                    try validate(style, reservesValue: stored.vertex != nil, domain: "vertex")
                    attributes.merge(style) { _, value in value }
                }

                if attributes.isEmpty {
                    lines.append("  \(id);")
                } else {
                    let attrs = formatAttributes(attributes)
                    lines.append("  \(id) [\(attrs)];")
                }
            }

            // Edges
            var strictEdges: Set<Pair<String, String>> = []
            for edge in graph.edges() {
                let endpoints = try ids.endpoints(of: edge, in: graph)

                let sourceId = Self.identifier(endpoints.source)
                let destinationId = Self.identifier(endpoints.target)
                if strict {
                    let key = DOTDocument.strictEdgeKey(from: endpoints.source, to: endpoints.target, directed: directed)
                    guard strictEdges.insert(key).inserted else {
                        throw SerializationError.invalidFormat(
                            "Strict DOT would merge \(sourceId) \(edgeOp) \(destinationId) with an earlier edge. Use strict: false to preserve both."
                        )
                    }
                }
                var attributes = edgeValues(edge)
                if let value = stored.edge?(edge) { attributes[storedValueName] = serializedText(of: value) }
                if let style = edgeStyle?(edge) {
                    try validate(style, reservesValue: stored.edge != nil, domain: "edge")
                    attributes.merge(style) { _, value in value }
                }

                if attributes.isEmpty {
                    lines.append("  \(sourceId) \(edgeOp) \(destinationId);")
                } else {
                    let attrs = formatAttributes(attributes)
                    lines.append("  \(sourceId) \(edgeOp) \(destinationId) [\(attrs)];")
                }
            }

            lines.append("}")

            let result = lines.joined(separator: "\n")
            guard let data = result.data(using: .utf8) else {
                throw SerializationError.encodingFailed(NSError(domain: "UTF8", code: -1))
            }
            return data
        }

        // MARK: - Private Helpers

        /// `name` as a DOT identifier: bare when it is a plain name or a number, quoted otherwise.
        ///
        /// A plain name is ASCII letters, digits and underscores, not starting with a digit, and not a keyword.
        /// A number is an optional minus sign followed by digits with at most one decimal point.
        static func identifier(_ name: String) -> String {
            var scalars = name.unicodeScalars.makeIterator()
            guard let first = scalars.next() else { return quoted(name) }

            func isLetter(_ scalar: Unicode.Scalar) -> Bool { ("a" ... "z").contains(scalar) || ("A" ... "Z").contains(scalar) || scalar == "_" }
            func isDigit(_ scalar: Unicode.Scalar) -> Bool { ("0" ... "9").contains(scalar) }

            if isLetter(first) {
                while let scalar = scalars.next() {
                    guard isLetter(scalar) || isDigit(scalar) else { return quoted(name) }
                }
                return DOTKeywords.all.contains(name.lowercased()) ? quoted(name) : name
            }

            var hasDigit = isDigit(first)
            var hasPoint = first == "."
            guard hasDigit || hasPoint || first == "-" else { return quoted(name) }
            while let scalar = scalars.next() {
                if isDigit(scalar) {
                    hasDigit = true
                } else if scalar == ".", !hasPoint {
                    hasPoint = true
                } else {
                    return quoted(name)
                }
            }
            return hasDigit ? name : quoted(name)
        }

        // DOT delimiters are individual scalars even when a combining mark follows one.
        private static func quoted(_ text: String) -> String {
            var result = "\""
            for scalar in text.unicodeScalars {
                if scalar == "\\" || scalar == "\"" { result.append("\\") }
                result.unicodeScalars.append(scalar)
            }
            result.append("\"")
            return result
        }

        private func formatAttributes(_ attrs: [String: String]) -> String {
            attrs.keys.sorted().map { key in
                "\(Self.identifier(key))=\(Self.quoted(attrs[key]!))"
            }.joined(separator: ", ")
        }

    }

    extension DeserializationFormat {
        /// Creates a DOT (Graphviz) format for reading graphs back from DOT text.
        ///
        /// - Returns: A DOT deserialization format targeting graph type `G`.
        public static func dot<G>() -> Self where Self == DOTFormat<G> {
            .init()
        }
    }

    extension ParsedTopology {
        @usableFromInline
        init(dot data: Data) throws {
            let document = try DOTDocument(data)
            self.init(vertexCount: document.vertices.count, edges: document.edges.map { ($0.source, $0.destination) })
        }
    }

    extension DOTDocument {
        fileprivate init(_ data: Data) throws {
            guard let text = String(data: data, encoding: .utf8) else {
                throw SerializationError.invalidFormat("DOT input is not valid UTF-8")
            }
            try self.init(parsing: text)
        }
    }

    extension DOTFormat: DeserializationFormat where G: MutableGraph {
        /// Adds the vertices and edges that DOT text describes to `graph`.
        ///
        /// Reads what Graphviz and other tools write, including subgraphs, ports, and statements without semicolons.
        /// An edge to a subgraph connects to each vertex in it, and a `strict` graph has at most one edge between
        /// two vertices. Names serve only to match vertices with edges, because the graph assigns its own descriptors.
        ///
        /// An undirected edge, such as `a -- b`, is added once, from `a` to `b`. Use `undirected()` on the graph to follow
        /// it both ways.
        ///
        /// Subgraphs, ports, graph attributes and comments leave nothing in the graph. To restore vertex and edge attributes
        /// as properties, use ``deserialize(_:into:vertexProperties:edgeProperties:)``.
        ///
        /// - Throws: ``SerializationError/invalidFormat(_:)`` when the text is not a single DOT graph
        ///   or the destination cannot retain all accepted edges.
        @inlinable
        public func deserialize(_ data: Data, into graph: inout G) throws {
            try ParsedTopology(dot: data).append(to: &graph)
        }

        /// Adds the vertices and edges in `data`, handing over the attributes of each.
        private func read(
            _ data: Data,
            into graph: inout G,
            vertexAttributes: (inout G, G.VertexDescriptor, [String: SerializedValue]) throws -> Void,
            edgeAttributes: (inout G, G.EdgeDescriptor, [String: SerializedValue]) throws -> Void
        ) throws {
            let document = try DOTDocument(data)
            try appendBatch(
                vertices: document.vertices,
                edges: document.edges,
                to: &graph,
                endpoints: { ($0.source, $0.destination) },
                addedVertex: vertexAttributes,
                addedEdge: { graph, descriptor, edge in try edgeAttributes(&graph, descriptor, edge.attributes) }
            )
        }
    }

    extension DOTFormat: KeyedDeserializationFormat {
        /// Reconstructs a ``KeyedGraph`` from DOT text.
        ///
        /// Names become keys, and `value` attributes become the stored values. DOT stores text, so a value is readable when
        /// its type is `LosslessStringConvertible` or is coded as its description. Use ``JSONFormat`` for structured values.
        public func deserialize<Key: Hashable & LosslessStringConvertible, VertexValue, EdgeValue>(
            _ data: Data,
            into graph: inout KeyedGraph<Key, VertexValue, EdgeValue>
        ) throws {
            let document = try DOTDocument(data)
            let names = document.vertexNames
            try graph.add(
                vertices: zip(names, document.vertices).map { SerializedVertex(id: $0, value: $1[storedValueName]) },
                edges: document.edges.map {
                    SerializedEdge(source: names[$0.source], destination: names[$0.destination], value: $0.attributes[storedValueName])
                }
            )
        }
    }

    extension DOTFormat: PropertyDeserializationFormat where G: MutableGraph & MutablePropertyGraph {
        /// Reconstructs a graph and its properties from DOT text.
        ///
        /// A property is matched to the attribute with its name. `node […]` and `edge […]` statements set the values of
        /// vertices and edges that are added after them in the same subgraph.
        ///
        /// DOT stores text, so a value is readable when its type is `LosslessStringConvertible` or is coded as its
        /// description, like `UUID`. Use ``JSONFormat`` for structured values.
        public func deserialize(
            _ data: Data,
            into graph: inout G,
            vertexProperties: [any GraphProperty.Type],
            edgeProperties: [any GraphProperty.Type]
        ) throws {
            let vertices = NamedProperties(vertexProperties) { $0 as? any VertexProperty.Type }
            let edges = NamedProperties(edgeProperties) { $0 as? any EdgeProperty.Type }
            try read(
                data,
                into: &graph,
                vertexAttributes: { graph, vertex, values in
                    guard !vertices.fields.isEmpty, !values.isEmpty else { return }
                    try graph.readVertexProperties(vertices.matches(in: values), for: vertex)
                },
                edgeAttributes: { graph, edge, values in
                    guard !edges.fields.isEmpty, !values.isEmpty else { return }
                    try graph.readEdgeProperties(edges.matches(in: values), for: edge)
                }
            )
        }
    }

    extension DOTFormat: PropertySerializationFormat where G: PropertyGraph, G: IncidenceGraph {
        public func serialize(
            _ graph: G,
            vertexProperties: [any GraphProperty.Type],
            edgeProperties: [any GraphProperty.Type]
        ) throws -> Data {
            // A property with the name of the stored value would replace it in the attribute list.
            let stored = StoredValues(of: graph)
            let vertices = try NamedProperties(
                vertexProperties,
                domain: "vertex",
                reservedName: stored.vertex == nil ? nil : storedValueName
            ) { $0 as? any VertexProperty.Type }
            let edges = try NamedProperties(
                edgeProperties,
                domain: "edge",
                reservedName: stored.edge == nil ? nil : storedValueName
            ) { $0 as? any EdgeProperty.Type }
            return try render(
                graph,
                vertexValues: { vertex in
                    vertices.values(from: graph[vertex]) { serializedText(of: $0[$1]) }
                },
                edgeValues: { edge in
                    edges.values(from: graph[edge]) { serializedText(of: $0[$1]) }
                }
            )
        }
    }
#endif
