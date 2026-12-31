extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Groups mutually reachable vertices. The Connectivity trait provides
    /// `.tarjan()` for graphs that list vertices and outgoing edges.
    ///
    /// Use `result.areInSameComponent(a, b)` for repeated membership checks.
    /// Component indices belong to this result. The order can change when
    /// you switch between `.tarjan()` and `.kosaraju()`.
    @inlinable
    public func stronglyConnectedComponents(
        using algorithm: some StronglyConnectedComponentsAlgorithm<Self>
    ) -> StronglyConnectedComponentsResult<VertexDescriptor> {
        algorithm.stronglyConnectedComponents(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Groups mutually reachable vertices in topological order using Kosaraju.
        ///
        /// Each component precedes the components it leads to. For reverse
        /// topological order, choose `stronglyConnectedComponents(using: .tarjan())`
        /// or consume one group at a time with `graph.lazy.stronglyConnectedComponents()`.
        @inlinable
        public func stronglyConnectedComponents() -> StronglyConnectedComponentsResult<VertexDescriptor> {
            stronglyConnectedComponents(using: .kosaraju())
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Groups mutually reachable vertices in reverse topological order using Tarjan.
        ///
        /// Each component follows the components it leads to. For the opposite
        /// order, choose `.kosaraju()`. It builds incoming rows during its first
        /// pass if the graph lacks them.
        @inlinable
        public func stronglyConnectedComponents() -> StronglyConnectedComponentsResult<VertexDescriptor> {
            stronglyConnectedComponents(using: .tarjan())
        }
    }
#endif

/// A protocol for strongly connected components algorithms.
public protocol StronglyConnectedComponentsAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds strongly connected components in the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to find SCCs in
    ///   - observation: An optional algorithm observation.
    /// - Returns: The strongly connected components result
    func stronglyConnectedComponents(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> StronglyConnectedComponentsResult<Graph.VertexDescriptor>
}

extension ObservedAlgorithm: StronglyConnectedComponentsAlgorithm
where Base: StronglyConnectedComponentsAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func stronglyConnectedComponents(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> StronglyConnectedComponentsResult<Base.Graph.VertexDescriptor> {
        withObservation(observation) { base, combined in base.stronglyConnectedComponents(in: graph, observation: combined) }
    }
}

// MARK: - Result Type

/// Represents the result of a strongly connected components algorithm.
public struct StronglyConnectedComponentsResult<Vertex: Hashable> {
    /// The strongly connected components, where each inner array represents one component.
    public var components: [[Vertex]] { partition.groups }

    /// The indexed groups shared by membership queries and quotient graphs.
    public let partition: VertexPartition<Vertex>

    /// A mapping from each vertex to its component index.
    public var vertexToComponent: [Vertex: Int] { partition.vertexToGroup }

    /// The number of strongly connected components.
    public var componentCount: Int {
        components.count
    }

    /// Creates a new result with the given components.
    @inlinable
    public init(components: [[Vertex]]) {
        self.init(partition: VertexPartition(groups: components))
    }

    /// Uses an existing partition as the strongly connected components without checking connectivity.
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

extension StronglyConnectedComponentsResult: Sendable where Vertex: Sendable {}

extension StronglyConnectedComponentsResult {
    /// Returns whether two vertices are in the same strongly connected component.
    @inlinable
    public func areInSameComponent(_ vertex1: Vertex, _ vertex2: Vertex) -> Bool {
        partition.areInSameGroup(vertex1, vertex2)
    }
}

extension StronglyConnectedComponentsResult: Equatable where Vertex: Equatable {
    @inlinable
    public static func == (lhs: StronglyConnectedComponentsResult<Vertex>, rhs: StronglyConnectedComponentsResult<Vertex>) -> Bool {
        lhs.partition == rhs.partition
    }
}

extension StronglyConnectedComponentsResult: Hashable where Vertex: Hashable {
    @inlinable
    public func hash(into hasher: inout Hasher) {
        partition.hash(into: &hasher)
    }
}

extension StronglyConnectedComponentsAlgorithm {
    /// Finds strongly connected components without observing algorithm events.
    @inlinable
    public func stronglyConnectedComponents(
        in graph: Graph
    ) -> StronglyConnectedComponentsResult<Graph.VertexDescriptor> {
        stronglyConnectedComponents(in: graph, observation: nil)
    }
}
