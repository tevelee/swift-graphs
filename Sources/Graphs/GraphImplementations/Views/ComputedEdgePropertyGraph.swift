extension Graph {
    /// Creates a computed edge property graph that dynamically calculates edge properties.
    ///
    /// Other edge property keys read through to the base graph.
    ///
    /// - Parameters:
    ///   - property: The type of property to compute
    ///   - compute: A closure that computes the property value for each edge
    /// - Returns: A computed edge property graph
    @inlinable
    public func withEdgeProperty<Property: EdgeProperty>(
        for property: Property.Type = Property.self,
        _ compute: @escaping (EdgeDescriptor, Self) -> Property.Value
    ) -> ComputedEdgePropertyGraph<Self, Property> {
        ComputedEdgePropertyGraph(base: self, compute: compute)
    }
}

/// A graph that dynamically computes edge properties on demand.
///
/// ComputedEdgePropertyGraph wraps a base graph and provides computed edge properties
/// that are calculated dynamically when accessed. This is useful for properties that
/// are expensive to store but can be computed efficiently on demand.
public struct ComputedEdgePropertyGraph<Base: Graph, Property: EdgeProperty> {
    /// The graph whose stored properties and structure the view reads.
    public var base: Base
    /// Computes the property of an edge from the base graph.
    public let compute: (Base.EdgeDescriptor, Base) -> Property.Value

    /// Creates a view that computes the property of each edge.
    @inlinable
    public init(base: Base, compute: @escaping (Base.EdgeDescriptor, Base) -> Property.Value) {
        self.base = base
        self.compute = compute
    }
}

extension ComputedEdgePropertyGraph where Base.EdgeDescriptor: Hashable {
    /// The dictionary map type for stored edge properties.
    public typealias UnderlyingPropertyMap = DictionaryPropertyMap<Base.EdgeDescriptor, EdgePropertyValues>
}

extension ComputedEdgePropertyGraph: Graph where Base: Graph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor
}

extension ComputedEdgePropertyGraph: VertexListGraph where Base: VertexListGraph {
    public typealias Vertices = Base.Vertices

    @inlinable
    public func vertices() -> Vertices { base.vertices() }

    @inlinable
    public var vertexCount: Int { base.vertexCount }
}

extension ComputedEdgePropertyGraph: EdgeListGraph where Base: EdgeListGraph {
    public typealias Edges = Base.Edges

    @inlinable
    public func edges() -> Edges { base.edges() }

    @inlinable
    public var edgeCount: Int { base.edgeCount }
}

extension ComputedEdgePropertyGraph: IncidenceGraph where Base: IncidenceGraph {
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

extension ComputedEdgePropertyGraph: BidirectionalGraph where Base: BidirectionalGraph {
    public typealias IncomingEdges = Base.IncomingEdges

    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges { base.incomingEdges(of: vertex) }

    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { base.inDegree(of: vertex) }
}

extension ComputedEdgePropertyGraph: MutableGraph where Base: VertexMutableGraph & EdgeMutableGraph {}

extension ComputedEdgePropertyGraph: EdgeMutableGraph where Base: EdgeMutableGraph {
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

extension ComputedEdgePropertyGraph: VertexMutableGraph where Base: VertexMutableGraph {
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

extension ComputedEdgePropertyGraph: MutableBinaryIncidenceGraph where Base: MutableBinaryIncidenceGraph {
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

extension ComputedEdgePropertyGraph: MutableBipartiteGraph where Base: MutableBipartiteGraph {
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

extension ComputedEdgePropertyGraph: VertexPropertyGraph where Base: VertexPropertyGraph {
    public typealias VertexProperties = Base.VertexProperties
    @inlinable
    public subscript(vertex: VertexDescriptor) -> VertexProperties { base[vertex] }
}

extension ComputedEdgePropertyGraph: MutableVertexPropertyGraph where Base: MutableVertexPropertyGraph {
    #if compiler(>=6.2)
        /// The properties of the vertex in the base graph.
        @inlinable
        public subscript(vertex: VertexDescriptor) -> VertexProperties {
            get { base[vertex] }
            set { base[vertex] = newValue }
            _modify { yield &base[vertex] }
        }
    #else
        /// The properties of the vertex in the base graph.
        @inlinable
        public subscript(vertex: VertexDescriptor) -> VertexProperties {
            get { base[vertex] }
            set { base[vertex] = newValue }
        }
    #endif
}

extension ComputedEdgePropertyGraph: EdgePropertyGraph {
    public typealias EdgeProperties = ComputedEdgeProperties<EdgePropertyValues, Property>
    @inlinable
    public subscript(edge: EdgeDescriptor) -> EdgeProperties {
        let properties = (base as? any EdgePropertyGraph)?.edgeProperties(for: edge)
        return .init(inheriting: properties) { compute(edge, base) }
    }
}

extension EdgePropertyGraph {
    // Erase the descriptor for runtimes predating constrained existential casts.
    @inlinable
    func edgeProperties(for descriptor: Any) -> (any Graphs.EdgeProperties)? {
        guard let edge = descriptor as? EdgeDescriptor else { return nil }
        return self[edge]
    }
}

/// A property map that dynamically computes edge properties.
///
/// ComputedEdgePropertyMap wraps a base property map and provides computed properties
/// that are calculated dynamically when accessed.
public struct ComputedEdgePropertyMap<
    Base: PropertyMap,
    Property: EdgeProperty
>: PropertyMap
where
    Base.Value: EdgeProperties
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
    public subscript(key: Base.Key) -> ComputedEdgeProperties<Base.Value, Property> {
        .init(base: base[key]) {
            compute(key)
        }
    }
}

extension ComputedEdgePropertyMap: ConditionalMemoization {
    @usableFromInline var canMemoize: (() -> Bool)? { base.memoizationCheck }
}

/// Edge properties that include computed values.
///
/// ComputedEdgeProperties combines base edge properties with computed properties,
/// providing a unified interface for accessing both stored and computed edge data.
public struct ComputedEdgeProperties<Base: EdgeProperties, Property: EdgeProperty>: EdgeProperties {
    /// The stored properties.
    public var base: Base
    /// The calculation used by the subscript until this copy receives a value for the key.
    public let compute: () -> Property.Value

    @usableFromInline var inherited: (any EdgeProperties)?
    // A stored value already in the base must not shadow the computation.
    @usableFromInline var overridesComputedValue = false

    /// Combines stored properties with a computed one.
    @inlinable
    public init(base: Base, compute: @escaping () -> Property.Value) {
        self.base = base
        self.compute = compute
    }

    @inlinable
    public subscript<P: EdgeProperty>(property: P.Type) -> P.Value {
        get {
            if !overridesComputedValue, property == Property.self, let value = compute() as? P.Value {
                return value
            }
            if let inherited, let overrides = base as? EdgePropertyValues {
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

extension ComputedEdgeProperties where Base == EdgePropertyValues {
    @inlinable
    init(inheriting properties: (any EdgeProperties)?, compute: @escaping () -> Property.Value) {
        if let stored = properties as? Base {
            self.init(base: stored, compute: compute)
        } else {
            self.init(base: Base(), compute: compute)
            inherited = properties
        }
    }
}

extension ComputedEdgePropertyGraph: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    @inlinable
    public var exposesBothIncidences: Bool { base.exposesBothIncidences }
}

extension ComputedEdgePropertyGraph: PropertyGraph where Base: VertexPropertyGraph {}
