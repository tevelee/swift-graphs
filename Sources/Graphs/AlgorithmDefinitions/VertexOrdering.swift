/// A protocol for vertex ordering algorithms.
public protocol VertexOrderingAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Orders the vertices of a graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to order vertices for
    ///   - observation: An optional algorithm observation
    /// - Returns: An array of vertex descriptors in the computed order
    func vertexOrder(in graph: Graph, observation: AlgorithmObservation<Event>?) -> [Graph.VertexDescriptor]
}

extension ObservedAlgorithm: VertexOrderingAlgorithm where Base: VertexOrderingAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func vertexOrder(in graph: Base.Graph, observation: AlgorithmObservation<Base.Event>?) -> [Base.Graph.VertexDescriptor] {
        withObservation(observation) { base, combined in base.vertexOrder(in: graph, observation: combined) }
    }
}

/// Result of a vertex ordering algorithm.
public struct VertexOrdering<Vertex: Hashable> {
    /// The vertices in the computed order.
    public let orderedVertices: [Vertex]

    /// The first zero-based position of each vertex in the ordering.
    public let vertexPositions: [Vertex: Int]

    /// Creates a new vertex ordering result.
    ///
    /// - Parameter orderedVertices: The vertices in the computed order. Repeated
    ///   vertices keep their places in the array and share their first position in the index.
    @inlinable
    public init(orderedVertices: [Vertex]) {
        self.orderedVertices = orderedVertices
        self.vertexPositions = Dictionary(zip(orderedVertices, orderedVertices.indices), uniquingKeysWith: { first, _ in first })
    }

    @inlinable
    init(orderedVertices: [Vertex], cancellation: GraphCancellation) {
        let entries = zip(orderedVertices, orderedVertices.indices)
        // Hashing a vertex can cancel even after the strategy finished ordering it.
        var positions = [Vertex: Int](minimumCapacity: orderedVertices.count)
        positions.merge(cancellation.elements(entries), uniquingKeysWith: { first, _ in first })
        if cancellation.hasRunOut {
            self.orderedVertices = []
            self.vertexPositions = [:]
        } else {
            self.orderedVertices = orderedVertices
            self.vertexPositions = positions
        }
    }

    /// Get the position of a vertex in the ordering.
    ///
    /// - Parameter vertex: The vertex to look up
    /// - Returns: The first zero-based position of the vertex, or nil if not found
    @inlinable
    public func position(of vertex: Vertex) -> Int? {
        vertexPositions[vertex]
    }

    /// Get the vertex at a specific position.
    ///
    /// - Parameter position: The 0-based position
    /// - Returns: The vertex at that position, or nil if out of bounds
    @inlinable
    public func vertex(at position: Int) -> Vertex? {
        guard position >= 0 && position < orderedVertices.count else { return nil }
        return orderedVertices[position]
    }
}

extension VertexOrdering: Sendable where Vertex: Sendable {}

/// Extension to add ordering capabilities to graphs
#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Order the vertices of this graph using the specified algorithm.
    ///
    /// Built-in orderings that need incoming edges can index them in one pass over
    /// outgoing edges, using O(V + E) extra space. Incoming ties follow source
    /// listing order when the graph does not supply its own incoming rows.
    ///
    /// - Parameter algorithm: The ordering algorithm to use
    /// - Returns: A vertex ordering containing the ordered vertices, or an empty ordering
    ///   if task cancellation interrupts the query on a cancellation-aware graph.
    @inlinable
    public func vertexOrder<Algorithm: VertexOrderingAlgorithm>(
        using algorithm: Algorithm
    ) -> VertexOrdering<VertexDescriptor> where Algorithm.Graph == Self {
        let cancellation = GraphCancellation(Self.self)
        guard cancellation.enabled else { return VertexOrdering(orderedVertices: orderedVertices(using: algorithm)) }
        guard let vertices = cancellation.checkedRead(orderedVertices(using: algorithm)) else {
            return VertexOrdering(orderedVertices: [])
        }
        return VertexOrdering(orderedVertices: vertices, cancellation: cancellation)
    }

    /// Skip the position index when only the sequence of vertices is needed.
    @inlinable
    func orderedVertices(using algorithm: some VertexOrderingAlgorithm<Self>) -> [VertexDescriptor] {
        algorithm.vertexOrder(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Orders vertices using Smallest Last Vertex Ordering as the default.
        /// This is particularly effective for graph coloring algorithms.
        ///
        /// - Returns: A vertex ordering containing the ordered vertices, or an empty ordering
        ///   if task cancellation interrupts the query on a cancellation-aware graph.
        @inlinable
        public func vertexOrder() -> VertexOrdering<VertexDescriptor> {
            vertexOrder(using: .smallestLastVertex())
        }
    }
#endif

extension VertexOrderingAlgorithm {
    /// Orders graph vertices without observing algorithm events.
    @inlinable
    public func vertexOrder(in graph: Graph) -> [Graph.VertexDescriptor] {
        vertexOrder(in: graph, observation: nil)
    }
}
