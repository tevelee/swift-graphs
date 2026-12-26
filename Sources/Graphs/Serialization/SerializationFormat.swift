#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    /// A protocol for graph serialization formats.
    ///
    /// Conformers require an ``IncidenceGraph`` so that every edge's endpoints can be resolved
    /// directly; this lets serialization fail loudly (throwing ``SerializationError``) rather than
    /// silently dropping edges whose endpoints cannot be determined.
    public protocol SerializationFormat {
        /// The graph to save.
        associatedtype G: VertexListGraph & EdgeListGraph & IncidenceGraph where G.VertexDescriptor: SerializableDescriptor

        /// Writes the vertices and edges of a graph.
        ///
        /// The JSON, GraphML and DOT writers require a unique identifier for each
        /// listed vertex. Each edge must reference two declared identifiers.
        func serialize(_ graph: G) throws -> Data
    }

    /// A serialization format that also writes selected properties of vertices and edges.
    public protocol PropertySerializationFormat: SerializationFormat where G: PropertyGraph, G: IncidenceGraph {
        /// Writes the vertices and edges of a graph together with the listed properties.
        func serialize(
            _ graph: G,
            vertexProperties: [any GraphProperty.Type],
            edgeProperties: [any GraphProperty.Type]
        ) throws -> Data
    }

    /// A protocol for graph deserialization formats (data → graph).
    ///
    /// Deserialization is the inverse of ``SerializationFormat``: it reads serialized
    /// `Data` and reconstructs the graph's structure into a mutable graph. Vertices are
    /// created in the order they appear and their serialized identifiers are used purely
    /// as a correspondence map so edges can be reconnected to the right vertices — the
    /// reconstructed graph assigns its own fresh descriptors.
    public protocol DeserializationFormat {
        /// The mutable graph type that vertices and edges are added to.
        associatedtype G: MutableGraph

        /// Reads a graph from `data`, adding its vertices and edges into `graph`.
        ///
        /// - Parameters:
        ///   - data: The serialized representation to read.
        ///   - graph: The mutable graph to populate. Existing contents are preserved;
        ///     deserialized vertices and edges are appended.
        /// - Throws: ``SerializationError`` if the data is malformed, references an unknown vertex,
        ///   or the destination cannot retain all accepted edges. The built-in formats remove a rejected batch.
        func deserialize(_ data: Data, into graph: inout G) throws
    }

    /// Keep the identifiers as written so an edge can reuse the exact spelling
    /// of its endpoints without requesting another vertex listing.
    struct SerializedVertexIDs {
        private var declared: Set<String> = []

        mutating func declare(_ vertex: some SerializableDescriptor) throws -> String {
            let id = vertex.serializedIdentifier
            guard declared.insert(id).inserted else {
                throw SerializationError.invalidFormat("duplicate vertex id '\(id)'")
            }
            return id
        }

        func endpoints<G: IncidenceGraph>(of edge: G.EdgeDescriptor, in graph: G) throws -> (source: String, target: String)
        where G.VertexDescriptor: SerializableDescriptor {
            guard let source = graph.source(of: edge), let destination = graph.destination(of: edge) else {
                throw SerializationError.missingDescriptorIdentifier
            }
            return try (reference(source), reference(destination))
        }

        private func reference(_ vertex: some SerializableDescriptor) throws -> String {
            let id = vertex.serializedIdentifier
            guard let index = declared.firstIndex(of: id) else { throw SerializationError.unknownVertexReference(id) }
            return declared[index]
        }
    }

    /// The vertices and edges of a document without their attributes.
    ///
    /// Parsing is the same for every graph type. Only `append` needs to specialize to the client's graph.
    @usableFromInline
    struct ParsedTopology {
        @usableFromInline let vertexCount: Int
        /// Each edge refers to positions among the vertices.
        @usableFromInline let edges: [(source: Int, target: Int)]

        init(vertexCount: Int, edges: [(source: Int, target: Int)]) {
            self.vertexCount = vertexCount
            self.edges = edges
        }

        /// - Throws: ``SerializationError`` for a repeated vertex id, or an edge to an unknown one.
        init<Vertex, Edge>(
            vertices: [Vertex],
            edges: [Edge],
            vertexID: (Vertex) throws -> String,
            endpoints: (Edge) throws -> (String, String)
        ) throws {
            var positions: [String: Int] = [:]
            positions.reserveCapacity(vertices.count)
            for (index, vertex) in vertices.enumerated() {
                let id = try vertexID(vertex)
                guard positions.updateValue(index, forKey: id) == nil else {
                    throw SerializationError.invalidFormat("duplicate vertex id '\(id)'")
                }
            }

            var resolved: [(source: Int, target: Int)] = []
            resolved.reserveCapacity(edges.count)
            for edge in edges {
                let (source, target) = try endpoints(edge)
                guard let from = positions[source] else { throw SerializationError.unknownVertexReference(source) }
                guard let to = positions[target] else { throw SerializationError.unknownVertexReference(target) }
                resolved.append((from, to))
            }
            self.init(vertexCount: vertices.count, edges: resolved)
        }

        @usableFromInline
        func append<G: MutableGraph & EdgeListGraph>(to graph: inout G) throws {
            try appendBatch(vertices: 0 ..< vertexCount, edges: edges, to: &graph, endpoints: { $0 })
        }
    }

    extension DeserializationFormat where G: EdgeListGraph {
        /// Resolve file-local IDs before mutating the destination. Keep positions rather than
        /// assuming the graph's new descriptors are consecutive or start at zero.
        func appendGraph<Vertex, Edge>(
            vertices: [Vertex],
            edges: [Edge],
            to graph: inout G,
            vertexID: (Vertex) throws -> String,
            endpoints: (Edge) throws -> (String, String),
            addedVertex: (inout G, G.VertexDescriptor, Vertex) throws -> Void,
            addedEdge: (inout G, G.EdgeDescriptor, Edge) throws -> Void
        ) throws {
            let topology = try ParsedTopology(vertices: vertices, edges: edges, vertexID: vertexID, endpoints: endpoints)
            try appendBatch(
                vertices: vertices,
                edges: zip(topology.edges, edges),
                to: &graph,
                endpoints: { $0.0 },
                addedVertex: addedVertex,
                addedEdge: { graph, descriptor, row in try addedEdge(&graph, descriptor, row.1) }
            )
        }
    }

    /// All endpoints refer to positions in this batch. If a property or insertion fails,
    /// removing these vertices also removes all edges added by this read.
    func appendBatch<Vertex, Edge, G: MutableGraph & EdgeListGraph>(
        vertices: some Collection<Vertex>,
        edges: some Sequence<Edge>,
        to graph: inout G,
        endpoints: (Edge) -> (Int, Int),
        addedVertex: (inout G, G.VertexDescriptor, Vertex) throws -> Void = { _, _, _ in },
        addedEdge: (inout G, G.EdgeDescriptor, Edge) throws -> Void = { _, _, _ in }
    ) throws {
        var descriptors: [G.VertexDescriptor] = []
        descriptors.reserveCapacity(vertices.count)
        do {
            for vertex in vertices {
                let descriptor = graph.addVertex()
                descriptors.append(descriptor)
                try addedVertex(&graph, descriptor, vertex)
            }
            let initialCount = graph.edgeCount
            var accepted = 0
            for edge in edges {
                let (from, to) = endpoints(edge)
                guard let descriptor = graph.addEdge(from: descriptors[from], to: descriptors[to]) else { continue }
                accepted += 1
                try addedEdge(&graph, descriptor, edge)
            }
            // An insertion can return an existing descriptor or replace an earlier edge.
            guard graph.edgeCount - initialCount == accepted else {
                throw SerializationError.invalidFormat("the destination graph cannot retain all \(accepted) accepted edges")
            }
        } catch {
            for vertex in descriptors.reversed() { graph.remove(vertex: vertex) }
            throw error
        }
    }

    /// A protocol for formats that restore a ``KeyedGraph``, including its keys and the values it stores.
    ///
    /// Other graphs assign their own descriptors while reading. A keyed graph keeps the identifiers in the file as its keys,
    /// so its key type has to be `LosslessStringConvertible`, with a description that equals its
    /// ``SerializableDescriptor/serializedIdentifier``. `String` and `Int` are.
    public protocol KeyedDeserializationFormat: SerializationFormat {
        /// Reads a graph from `data`, adding its vertices and edges with their values into `graph`.
        ///
        /// A vertex that is already in the graph keeps its edges and takes the value in the file.
        /// Nothing is read for a `Void` value, and a missing `Optional` value is `nil`.
        ///
        /// - Parameters:
        ///   - data: The serialized representation to read.
        ///   - graph: The graph to populate. Existing contents are preserved.
        /// - Throws: ``SerializationError`` if the data is malformed, or if a key or value is missing or does not fit its type.
        ///   `graph` is unchanged then.
        func deserialize<Key: Hashable & LosslessStringConvertible, VertexValue, EdgeValue>(
            _ data: Data,
            into graph: inout KeyedGraph<Key, VertexValue, EdgeValue>
        ) throws
    }

    /// A protocol for deserialization formats that restore the properties of vertices and edges.
    ///
    /// This is the inverse of ``PropertySerializationFormat``. Pass the same property types for reading as for writing.
    public protocol PropertyDeserializationFormat: DeserializationFormat where G: MutablePropertyGraph {
        /// Reads a graph from `data`, adding its vertices, edges and the requested properties into `graph`.
        ///
        /// Properties are found by name, which is the type name unless a ``SerializableProperty`` declares another one.
        /// A property without a stored value keeps its default value, and stored values that are not requested are ignored.
        ///
        /// - Parameters:
        ///   - data: The serialized representation to read.
        ///   - graph: The mutable graph to populate. Existing contents are preserved.
        ///   - vertexProperties: The vertex property types to restore.
        ///   - edgeProperties: The edge property types to restore.
        /// - Throws: ``SerializationError`` if the data is malformed, a value does not fit its property,
        ///   or the destination cannot retain all accepted edges.
        func deserialize(
            _ data: Data,
            into graph: inout G,
            vertexProperties: [any GraphProperty.Type],
            edgeProperties: [any GraphProperty.Type]
        ) throws
    }

    /// Errors that can occur during graph serialization or deserialization.
    ///
    /// Match the cases to handle errors in code. The same explanation is available
    /// through `description` and Foundation’s `localizedDescription`.
    public enum SerializationError: LocalizedError, CustomStringConvertible {
        /// An edge has no source or destination descriptor from which to obtain a vertex identifier.
        case missingDescriptorIdentifier
        /// The format cannot read or write a value. Holds the property name or stored value type.
        case unsupportedPropertyType(String)
        /// A value could not be written. Holds the error of the encoder.
        case encodingFailed(Error)
        /// The graph or file does not follow the format. Holds a description of the problem.
        case invalidFormat(String)
        /// An edge references an undeclared vertex. Holds the identifier.
        case unknownVertexReference(String)

        public var errorDescription: String? { description }

        public var description: String {
            switch self {
                case .missingDescriptorIdentifier:
                    return "Cannot write an edge because its source or destination is missing"
                case .unsupportedPropertyType(let type):
                    return "Unsupported value type for '\(type)'"
                case .encodingFailed(let error):
                    return "Encoding failed: \(error)"
                case .invalidFormat(let detail):
                    return "Invalid serialized format: \(detail)"
                case .unknownVertexReference(let id):
                    return "Edge references unknown vertex id '\(id)'"
            }
        }
    }
#endif
