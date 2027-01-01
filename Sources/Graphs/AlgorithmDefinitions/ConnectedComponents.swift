/// An event stream that reports the vertices of each completed component.
///
/// The strategy determines whether connectivity is weak or strong and
/// which order the components and their vertices appear in.
public protocol ComponentFinishedEvent {
    /// A vertex in the component.
    associatedtype ComponentVertex

    /// Returns the completed component, or nil for any other event.
    static func finishedComponent(from event: Self) -> [ComponentVertex]?
}

extension AlgorithmEventCase where Event: ComponentFinishedEvent, Payload == [Event.ComponentVertex] {
    /// Selects completed components in the order the strategy reports them.
    public static var componentFinished: Self { .init(Event.finishedComponent) }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Groups vertices by weak connectivity. The Connectivity trait provides
    /// `.dfs()` for graphs that list their vertices.
    ///
    /// Both `.dfs()` and `.unionFind()` ignore edge direction. Use
    /// `stronglyConnectedComponents(using:)` when every pair of vertices in a
    /// group must be mutually reachable.
    @inlinable
    public func connectedComponents(
        using algorithm: some ConnectedComponentsAlgorithm<Self>
    ) -> ConnectedComponentsResult<VertexDescriptor> {
        algorithm.connectedComponents(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Groups vertices by depth-first search, ignoring edge direction.
        ///
        /// Use `result.areInSameComponent(a, b)` for repeated membership checks.
        /// To process one group at a time, use `graph.lazy.connectedComponents()`.
        /// See <doc:LazyQueries>.
        @inlinable
        public func connectedComponents() -> ConnectedComponentsResult<VertexDescriptor> {
            connectedComponents(using: .dfs())
        }
    }
#endif

/// A protocol for connected components algorithms.
public protocol ConnectedComponentsAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds connected components in the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to find connected components in
    ///   - observation: An optional algorithm observation.
    /// - Returns: The connected components result
    func connectedComponents(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> ConnectedComponentsResult<Graph.VertexDescriptor>
}

extension ObservedAlgorithm: ConnectedComponentsAlgorithm
where Base: ConnectedComponentsAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func connectedComponents(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> ConnectedComponentsResult<Base.Graph.VertexDescriptor> {
        withObservation(observation) { base, combined in base.connectedComponents(in: graph, observation: combined) }
    }
}

// MARK: - Result Type

/// Represents the result of a connected components algorithm.
public struct ConnectedComponentsResult<Vertex: Hashable> {
    /// The connected components, where each inner array represents one component.
    public var components: [[Vertex]] { partition.groups }

    /// The indexed groups shared by membership queries and quotient graphs.
    public let partition: VertexPartition<Vertex>

    /// A mapping from each vertex to its component index.
    public var vertexToComponent: [Vertex: Int] { partition.vertexToGroup }

    /// The number of connected components.
    public var componentCount: Int {
        components.count
    }

    /// Creates a new result with the given components.
    @inlinable
    public init(components: [[Vertex]]) {
        self.init(partition: VertexPartition(groups: components))
    }

    /// Uses an existing partition as the weakly connected components without checking connectivity.
    /// - Complexity: O(1). The result shares the partition’s groups and membership index.
    @_disfavoredOverload
    @inlinable
    public init(partition: VertexPartition<Vertex>) {
        self.partition = partition
    }

    @usableFromInline
    init(components: [[Vertex]], cancellation: GraphCancellation) {
        self.init(partition: VertexPartition(groups: components, cancellation: cancellation))
    }

    /// Returns the component index for the given vertex.
    @inlinable
    public func componentIndex(for vertex: Vertex) -> Int? {
        partition.groupIndex(for: vertex)
    }

    /// Returns the component containing the given vertex.
    @inlinable
    public func component(containing vertex: Vertex) -> [Vertex]? {
        partition.group(containing: vertex)
    }
}

extension ConnectedComponentsResult: Sendable where Vertex: Sendable {}

extension ConnectedComponentsResult {
    /// Returns whether two vertices are in the same connected component.
    @inlinable
    public func areInSameComponent(_ vertex1: Vertex, _ vertex2: Vertex) -> Bool {
        partition.areInSameGroup(vertex1, vertex2)
    }
}

extension ConnectedComponentsResult: Equatable where Vertex: Equatable {
    @inlinable
    public static func == (lhs: ConnectedComponentsResult<Vertex>, rhs: ConnectedComponentsResult<Vertex>) -> Bool {
        lhs.partition == rhs.partition
    }
}

extension ConnectedComponentsResult: Hashable where Vertex: Hashable {
    @inlinable
    public func hash(into hasher: inout Hasher) {
        partition.hash(into: &hasher)
    }
}

extension ConnectedComponentsAlgorithm {
    /// Finds connected components without observing algorithm events.
    @inlinable
    public func connectedComponents(in graph: Graph) -> ConnectedComponentsResult<Graph.VertexDescriptor> {
        connectedComponents(in: graph, observation: nil)
    }
}
