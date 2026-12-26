#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    /// The name under which every format saves a value that the graph itself stores.
    let storedValueName = "value"

    /// Reads the values that a graph stores on its vertices and edges, such as the weights of a ``WeightedGraph``.
    ///
    /// These belong to the graph rather than to a named property, so every format saves them without being asked.
    /// A graph that stores nothing, or only `NoValue` or `Void`, has no reader and its output stays the same.
    struct StoredValues<G: Graph> {
        let vertex: ((G.VertexDescriptor) -> Any)?
        let edge: ((G.EdgeDescriptor) -> Any)?

        init(of graph: G) {
            vertex = (graph as? any VertexValuedGraph).flatMap { Self.vertexReader(for: $0) }
            edge = (graph as? any EdgeValuedGraph).flatMap { Self.edgeReader(for: $0) }
        }

        // `Valued` is `G` whenever these run, which the compiler cannot see. The casts recover it.
        private static func vertexReader<Valued: VertexValuedGraph>(for graph: Valued) -> ((G.VertexDescriptor) -> Any)? {
            guard Valued.VertexPayload.self != Void.self && Valued.VertexPayload.self != NoValue.self else { return nil }
            let read: (Valued.VertexDescriptor) -> Any = { graph.storedValue(of: $0) }
            return read as? (G.VertexDescriptor) -> Any
        }

        private static func edgeReader<Valued: EdgeValuedGraph>(for graph: Valued) -> ((G.EdgeDescriptor) -> Any)? {
            guard Valued.Payload.self != Void.self && Valued.Payload.self != NoValue.self else { return nil }
            let read: (Valued.EdgeDescriptor) -> Any = { graph[$0] }
            return read as? (G.EdgeDescriptor) -> Any
        }
    }

    /// A graph that stores a single value on every vertex.
    protocol VertexValuedGraph: Graph {
        associatedtype VertexPayload
        func storedValue(of vertex: VertexDescriptor) -> VertexPayload
    }

    extension KeyedGraph: VertexValuedGraph {
        func storedValue(of vertex: Key) -> VertexValue {
            guard let value = self[vertex] else { preconditionFailure("The vertex is not in the graph") }
            return value
        }
    }

    // Views that preserve vertex descriptors read values only for the vertices they expose.
    protocol VertexValueView: VertexValuedGraph {
        associatedtype Base: VertexValuedGraph where Base.VertexDescriptor == VertexDescriptor
        var base: Base { get }
    }

    extension VertexValueView {
        func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
    }

    extension FilteredGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension ReversedGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension OrderedIncidences: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension MemoizedGraph: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension IncomingEdgeIndex: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension InducedSubgraph: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension SelectedEdges: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension UndirectedGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension BipartiteGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension CancellableGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension ComputedVertexPropertyGraph: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension ComputedEdgePropertyGraph: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension DAGView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension MinimumSpanningForest: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension MinimumSpanningTree: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension ForestIndex: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension IndexedRootedTree: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension IndexedTree: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    extension MirroredBinaryForest: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        extension ComplementGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
    #endif

    // MARK: - Reading

    /// A vertex as a file describes it.
    struct SerializedVertex {
        var id: String
        var value: SerializedValue?
    }

    /// An edge as a file describes it.
    struct SerializedEdge {
        var source: String
        var destination: String
        var value: SerializedValue?
    }

    extension KeyedGraph where Key: LosslessStringConvertible {
        /// Adds the vertices and edges that a file describes. Everything is decoded before the first change,
        /// so an error leaves the graph as it was.
        mutating func add(vertices: [SerializedVertex], edges: [SerializedEdge]) throws {
            var keys: [String: Key] = [:]
            var vertexValues: [Key: VertexValue] = [:]
            keys.reserveCapacity(vertices.count)
            vertexValues.reserveCapacity(vertices.count)
            var order: [Key] = []
            order.reserveCapacity(vertices.count)
            for vertex in vertices {
                guard let key = Key(vertex.id) else {
                    throw SerializationError.invalidFormat("vertex id '\(vertex.id)' cannot be read as \(Key.self)")
                }
                let value = try SerializedValue.stored(vertex.value, as: VertexValue.self, on: "vertex '\(vertex.id)'")
                // Different ids can name the same key, such as "7" and "07" for an `Int`.
                guard vertexValues.updateValue(value, forKey: key) == nil else {
                    throw SerializationError.invalidFormat("duplicate vertex id '\(vertex.id)'")
                }
                keys[vertex.id] = key
                order.append(key)
            }

            var resolved: [(source: Key, destination: Key, value: EdgeValue)] = []
            resolved.reserveCapacity(edges.count)
            for edge in edges {
                guard let source = keys[edge.source] else { throw SerializationError.unknownVertexReference(edge.source) }
                guard let destination = keys[edge.destination] else { throw SerializationError.unknownVertexReference(edge.destination) }
                let value = try SerializedValue.stored(
                    edge.value,
                    as: EdgeValue.self,
                    on: "edge from '\(edge.source)' to '\(edge.destination)'"
                )
                resolved.append((source, destination, value))
            }

            for key in order { self[key] = vertexValues[key] }
            for edge in resolved { addEdge(from: edge.source, to: edge.destination, value: edge.value) }
        }
    }
#endif
