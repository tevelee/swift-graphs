extension Graph {
    /// Creates a computed vertex property graph that dynamically calculates vertex properties.
    ///
    /// Other vertex property keys read through to the base graph.
    ///
    /// - Parameters:
    ///   - property: The type of property to compute
    ///   - compute: A closure that computes the property value for each vertex
    /// - Returns: A computed vertex property graph
    @inlinable
    public func withVertexProperty<Property: VertexProperty>(
        for property: Property.Type = Property.self,
        _ compute: @escaping (VertexDescriptor, Self) -> Property.Value
    ) -> ComputedVertexPropertyGraph<Self, Property> {
        ComputedVertexPropertyGraph(base: self, compute: compute)
    }
}

/// A graph that dynamically computes vertex properties on demand.
///
/// ComputedVertexPropertyGraph wraps a base graph and provides computed vertex properties
/// that are calculated dynamically when accessed. This is useful for properties that
/// are expensive to store but can be computed efficiently on demand.
public struct ComputedVertexPropertyGraph<Base: Graph, Property: VertexProperty> {
    /// The graph whose stored properties and structure the view reads.
    public var base: Base
    /// Computes the property of a vertex from the base graph.
    public let compute: (Base.VertexDescriptor, Base) -> Property.Value

    /// Creates a view that computes the property of each vertex.
    @inlinable
    public init(base: Base, compute: @escaping (Base.VertexDescriptor, Base) -> Property.Value) {
        self.base = base
        self.compute = compute
    }
}

extension ComputedVertexPropertyGraph where Base.VertexDescriptor: Hashable {
    /// The dictionary map type for stored vertex properties.
    public typealias UnderlyingPropertyMap = DictionaryPropertyMap<Base.VertexDescriptor, VertexPropertyValues>
}

extension ComputedVertexPropertyGraph: Graph where Base: Graph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor
}

extension ComputedVertexPropertyGraph: VertexListGraph where Base: VertexListGraph {
    public typealias Vertices = Base.Vertices

    @inlinable
    public func vertices() -> Vertices { base.vertices() }

    @inlinable
    public var vertexCount: Int { base.vertexCount }
}

extension ComputedVertexPropertyGraph: EdgeListGraph where Base: EdgeListGraph {
    public typealias Edges = Base.Edges

    @inlinable
    public func edges() -> Edges { base.edges() }

    @inlinable
    public var edgeCount: Int { base.edgeCount }
}

extension ComputedVertexPropertyGraph: IncidenceGraph where Base: IncidenceGraph {
    public typealias OutgoingEdges = Base.OutgoingEdges

    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges { base.outgoingEdges(of: vertex) }

    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }

    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }

    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { base.outDegree(of: vertex) }
}

extension ComputedVertexPropertyGraph: BidirectionalGraph where Base: BidirectionalGraph {
    public typealias IncomingEdges = Base.IncomingEdges

    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges { base.incomingEdges(of: vertex) }

    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { base.inDegree(of: vertex) }
}

extension ComputedVertexPropertyGraph: MutableGraph where Base: VertexMutableGraph & EdgeMutableGraph {}

extension ComputedVertexPropertyGraph: EdgeMutableGraph where Base: EdgeMutableGraph {
    @discardableResult
    @inlinable
    public mutating func addEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        base.addEdge(from: source, to: destination)
    }

    #if swift(>=6.2)
        /// Removes an edge from the base graph.
        @inlinable
        public mutating func remove(edge: consuming EdgeDescriptor) {
            base.remove(edge: edge)
        }
    #else
        /// Removes an edge from the base graph.
        @inlinable
        public mutating func remove(edge: EdgeDescriptor) {
            base.remove(edge: edge)
        }
    #endif
}

extension ComputedVertexPropertyGraph: VertexMutableGraph where Base: VertexMutableGraph {
    @discardableResult
    @inlinable
    public mutating func addVertex() -> VertexDescriptor {
        base.addVertex()
    }

    #if swift(>=6.2)
        /// Removes a vertex from the base graph.
        @inlinable
        public mutating func remove(vertex: consuming VertexDescriptor) {
            base.remove(vertex: vertex)
        }
    #else
        /// Removes a vertex from the base graph.
        @inlinable
        public mutating func remove(vertex: VertexDescriptor) {
            base.remove(vertex: vertex)
        }
    #endif
}

extension ComputedVertexPropertyGraph: MutableBinaryIncidenceGraph where Base: MutableBinaryIncidenceGraph {
    /// Sets the left child using the base graph’s insertion and replacement rules.
    @discardableResult
    @inlinable
    public mutating func setLeftNeighbor(of parent: VertexDescriptor, to child: VertexDescriptor) -> EdgeDescriptor? {
        base.setLeftNeighbor(of: parent, to: child)
    }

    /// Sets the right child using the base graph’s insertion and replacement rules.
    @discardableResult
    @inlinable
    public mutating func setRightNeighbor(of parent: VertexDescriptor, to child: VertexDescriptor) -> EdgeDescriptor? {
        base.setRightNeighbor(of: parent, to: child)
    }
}

extension ComputedVertexPropertyGraph: MutableBipartiteGraph where Base: MutableBipartiteGraph {
    /// Adds a vertex to the specified partition of the base graph.
    @discardableResult
    @inlinable
    public mutating func addVertex(to partition: BipartitePartition) -> VertexDescriptor {
        base.addVertex(to: partition)
    }

    /// Moves a vertex in the base graph, removing its incident edges when it changes sides.
    @inlinable
    public mutating func move(vertex: VertexDescriptor, to newPartition: BipartitePartition) {
        base.move(vertex: vertex, to: newPartition)
    }
}

extension ComputedVertexPropertyGraph: EdgePropertyGraph where Base: EdgePropertyGraph {
    public typealias EdgeProperties = Base.EdgeProperties
    @inlinable
    public subscript(edge: EdgeDescriptor) -> EdgeProperties { base[edge] }
}

extension ComputedVertexPropertyGraph: MutableEdgePropertyGraph where Base: MutableEdgePropertyGraph {
    #if compiler(>=6.2)
        /// The properties of the edge in the base graph.
        @inlinable
        public subscript(edge: EdgeDescriptor) -> EdgeProperties {
            get { base[edge] }
            set { base[edge] = newValue }
            _modify { yield &base[edge] }
        }
    #else
        /// The properties of the edge in the base graph.
        @inlinable
        public subscript(edge: EdgeDescriptor) -> EdgeProperties {
            get { base[edge] }
            set { base[edge] = newValue }
        }
    #endif
}

extension ComputedVertexPropertyGraph: VertexPropertyGraph {
    public typealias VertexProperties = ComputedVertexProperties<VertexPropertyValues, Property>
    @inlinable
    public subscript(vertex: VertexDescriptor) -> VertexProperties {
        let properties = (base as? any VertexPropertyGraph)?.vertexProperties(for: vertex)
        return .init(inheriting: properties) { compute(vertex, base) }
    }
}

extension VertexPropertyGraph {
    // Erase the descriptor for runtimes predating constrained existential casts.
    @inlinable
    func vertexProperties(for descriptor: Any) -> (any Graphs.VertexProperties)? {
        guard let vertex = descriptor as? VertexDescriptor else { return nil }
        return self[vertex]
    }
}

/// A property map that dynamically computes vertex properties.
///
/// ComputedVertexPropertyMap wraps a base property map and provides computed properties
/// that are calculated dynamically when accessed.
public struct ComputedVertexPropertyMap<
    Base: PropertyMap,
    Property: VertexProperty
>: PropertyMap
where
    Base.Value: VertexProperties
{
    /// The map of stored properties.
    public var base: Base
    /// Computes the property for a key.
    public let compute: (Base.Key) -> Property.Value

    /// Creates a map that computes the property for each key.
    @inlinable
    public init(base: Base, compute: @escaping (Base.Key) -> Property.Value) {
        self.base = base
        self.compute = compute
    }

    @inlinable
    public subscript(key: Base.Key) -> ComputedVertexProperties<Base.Value, Property> {
        .init(base: base[key]) {
            compute(key)
        }
    }
}

extension ComputedVertexPropertyMap: ConditionalMemoization {
    @usableFromInline var canMemoize: (() -> Bool)? { base.memoizationCheck }
}

/// Vertex properties that include computed values.
///
/// ComputedVertexProperties combines base vertex properties with computed properties,
/// providing a unified interface for accessing both stored and computed vertex data.
public struct ComputedVertexProperties<Base: VertexProperties, Property: VertexProperty>: VertexProperties {
    /// The stored properties.
    public var base: Base
    /// The calculation used by the subscript until this copy receives a value for the key.
    public let compute: () -> Property.Value

    @usableFromInline var inherited: (any VertexProperties)?
    // A stored value already in the base must not shadow the computation.
    @usableFromInline var overridesComputedValue = false

    /// Combines stored properties with a computed one.
    @inlinable
    public init(base: Base, compute: @escaping () -> Property.Value) {
        self.base = base
        self.compute = compute
    }

    @inlinable
    public subscript<P: VertexProperty>(property: P.Type) -> P.Value {
        get {
            if !overridesComputedValue, property == Property.self, let value = compute() as? P.Value {
                return value
            }
            if let inherited, let overrides = base as? VertexPropertyValues {
                return overrides.storedValue(for: property) ?? inherited[property]
            }
            return base[property]
        }
        set {
            base[property] = newValue
            if property == Property.self { overridesComputedValue = true }
        }
    }
}

extension ComputedVertexProperties where Base == VertexPropertyValues {
    @inlinable
    init(inheriting properties: (any VertexProperties)?, compute: @escaping () -> Property.Value) {
        if let stored = properties as? Base {
            self.init(base: stored, compute: compute)
        } else {
            self.init(base: Base(), compute: compute)
            inherited = properties
        }
    }
}

extension ComputedVertexPropertyGraph: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    @inlinable
    public var exposesBothIncidences: Bool { base.exposesBothIncidences }
}

extension ComputedVertexPropertyGraph: PropertyGraph where Base: EdgePropertyGraph {}
