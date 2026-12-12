#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    extension SerializationFormat {
        /// Creates a DOT (Graphviz) format with the specified options.
        ///
        /// - Parameters:
        ///   - directed: Whether the graph is directed (default: true)
        ///   - graphName: The name of the graph (default: "G")
        ///   - strict: Whether to use strict mode (default: false)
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
    /// The DOT format is a plain text graph description language used by Graphviz.
    /// It supports both directed and undirected graphs with various attributes.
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

        public func serialize(_ graph: G) throws -> Data {
            var lines: [String] = []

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
            for vertex in graph.vertices() {
                let id = vertexIdentifier(vertex)
                lines.append("  \(id);")
            }

            // Edges
            for edge in graph.edges() {
                guard let source = graph.source(of: edge),
                    let destination = graph.destination(of: edge)
                else {
                    throw SerializationError.missingDescriptorIdentifier
                }
                lines.append("  \(vertexIdentifier(source)) \(edgeOp) \(vertexIdentifier(destination));")
            }

            lines.append("}")

            let result = lines.joined(separator: "\n")
            guard let data = result.data(using: .utf8) else {
                throw SerializationError.encodingFailed(NSError(domain: "UTF8", code: -1))
            }
            return data
        }

        // MARK: - Private Helpers

        private func vertexIdentifier(_ vertex: G.VertexDescriptor) -> String {
            Self.identifier(vertex.serializedIdentifier)
        }

        /// `name` as a DOT identifier: bare when it is a plain name or a number, quoted otherwise.
        ///
        /// A plain name is ASCII letters, digits and underscores, not starting with a digit, and not a keyword.
        /// A number is an optional minus sign followed by digits with at most one decimal point.
        static func identifier(_ name: String) -> String {
            let scalars = Array(name.unicodeScalars)
            func isLetter(_ scalar: Unicode.Scalar) -> Bool { ("a" ... "z").contains(scalar) || ("A" ... "Z").contains(scalar) || scalar == "_" }
            func isDigit(_ scalar: Unicode.Scalar) -> Bool { ("0" ... "9").contains(scalar) }
            let isPlainName =
                scalars.first.map(isLetter) == true && scalars.allSatisfy { isLetter($0) || isDigit($0) }
                && !DOTKeywords.all.contains(name.lowercased())
            let unsigned = scalars.first == "-" ? scalars.dropFirst() : scalars[...]
            let isNumber =
                unsigned.contains(where: isDigit) && unsigned.allSatisfy { isDigit($0) || $0 == "." }
                && unsigned.filter { $0 == "." }.count <= 1
            if isPlainName || isNumber { return name }
            return quoted(name)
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

    extension DOTFormat: DeserializationFormat where G: MutableGraph {
        /// Adds the vertices and edges that DOT text describes to `graph`.
        ///
        /// Reads what Graphviz and other tools write, including subgraphs, ports, and statements without semicolons.
        /// An edge to a subgraph connects to each vertex in it, and a `strict` graph has at most one edge between
        /// two vertices. Names serve only to match vertices with edges, because the graph assigns its own descriptors.
        ///
        /// Subgraphs, ports, graph attributes and comments leave nothing in the graph. To restore vertex and edge attributes
        /// as properties, use ``deserialize(_:into:vertexProperties:edgeProperties:)``.
        ///
        /// - Throws: ``SerializationError/invalidFormat(_:)`` when the text is not a single DOT graph. `graph` is unchanged then.
        public func deserialize(_ data: Data, into graph: inout G) throws {
            try read(data, into: &graph, vertexAttributes: { _, _, _ in }, edgeAttributes: { _, _, _ in })
        }

        /// Adds the vertices and edges in `data`, handing over the attributes of each.
        private func read(
            _ data: Data,
            into graph: inout G,
            vertexAttributes: (inout G, G.VertexDescriptor, [String: SerializedValue]) throws -> Void,
            edgeAttributes: (inout G, G.EdgeDescriptor, [String: SerializedValue]) throws -> Void
        ) throws {
            guard let text = String(data: data, encoding: .utf8) else {
                throw SerializationError.invalidFormat("DOT input is not valid UTF-8")
            }
            let document = try DOTDocument(parsing: text)
            var vertices: [G.VertexDescriptor] = []
            for attributes in document.vertices {
                let vertex = graph.addVertex()
                vertices.append(vertex)
                try vertexAttributes(&graph, vertex, attributes)
            }
            for edge in document.edges {
                guard let added = graph.addEdge(from: vertices[edge.source], to: vertices[edge.destination]) else { continue }
                try edgeAttributes(&graph, added, edge.attributes)
            }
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
            try read(
                data,
                into: &graph,
                vertexAttributes: { graph, vertex, values in try graph[vertex].read(vertexProperties, from: values) },
                edgeAttributes: { graph, edge, values in try graph[edge].read(edgeProperties, from: values) }
            )
        }
    }

    extension DOTFormat: PropertySerializationFormat where G: PropertyGraph, G: IncidenceGraph {
        public func serialize(
            _ graph: G,
            vertexProperties: [any GraphProperty.Type],
            edgeProperties: [any GraphProperty.Type]
        ) throws -> Data {
            var lines: [String] = []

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
            for vertex in graph.vertices() {
                let id = vertexIdentifier(vertex)
                let attributes = extractVertexProperties(
                    from: graph,
                    vertex: vertex,
                    propertyTypes: vertexProperties
                )

                if attributes.isEmpty {
                    lines.append("  \(id);")
                } else {
                    let attrs = formatAttributes(attributes)
                    lines.append("  \(id) [\(attrs)];")
                }
            }

            // Edges
            for edge in graph.edges() {
                guard let source = graph.source(of: edge),
                    let destination = graph.destination(of: edge)
                else {
                    throw SerializationError.missingDescriptorIdentifier
                }

                let sourceId = vertexIdentifier(source)
                let destinationId = vertexIdentifier(destination)
                let attributes = extractEdgeProperties(
                    from: graph,
                    edge: edge,
                    propertyTypes: edgeProperties
                )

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
