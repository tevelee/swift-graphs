extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Orders vertices by dependency. The Connectivity trait provides `.kahn()`
    /// for graphs that list their vertices.
    ///
    /// - Parameter algorithm: The algorithm to use for topological sorting.
    /// - Returns: The topological sort result.
    @inlinable
    public func topologicalSort(
        using algorithm: some TopologicalSortAlgorithm<Self>
    ) -> TopologicalSortResult<VertexDescriptor> {
        algorithm.topologicalSort(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Orders vertices by reverse DFS finish time and saves their earliest generations.
        /// Use `.kahn()` to choose among ready vertices by priority.
        ///
        /// - Returns: The topological sort result.
        @inlinable
        public func topologicalSort() -> TopologicalSortResult<VertexDescriptor> {
            topologicalSort(using: .dfs())
        }
    }
#endif

/// A protocol for algorithms that perform topological sorting.
public protocol TopologicalSortAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Performs topological sort on the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to sort topologically.
    ///   - observation: An optional algorithm observation.
    /// - Returns: The topological sort result.
    func topologicalSort(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> TopologicalSortResult<Graph.VertexDescriptor>
}

extension ObservedAlgorithm: TopologicalSortAlgorithm
where Base: TopologicalSortAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func topologicalSort(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> TopologicalSortResult<Base.Graph.VertexDescriptor> {
        withObservation(observation) { base, combined in base.topologicalSort(in: graph, observation: combined) }
    }
}

// MARK: - Result Type

/// Represents the result of a topological sort algorithm.
public struct TopologicalSortResult<Vertex: Hashable> {
    /// The topologically sorted vertices.
    public let sortedVertices: [Vertex]

    // Keep the original vertex order for ties. DFS and a priority queue can interleave
    // generations, so only FIFO can use boundaries in the sorted order.
    @usableFromInline enum GenerationPlan {
        case fifo(vertices: [Vertex], ends: [Int])
        case levels(vertices: [Vertex], levels: [Int])
    }
    @usableFromInline var generationPlan: GenerationPlan?

    // A view validates the same graph immediately after sorting. A standalone
    // order can also be verified on a different graph with fewer edges.
    @usableFromInline var scannedIncidences: Int?

    /// Whether the graph contains a cycle (making topological sort impossible).
    public let hasCycle: Bool

    /// One cycle that prevents the sort, or an empty array when the graph is acyclic.
    ///
    /// Each vertex has an edge to the next one, and the last has an edge to the first.
    /// A graph can have further cycles that are not reported.
    public let cycleVertices: [Vertex]

    /// Creates a new result with the given sorted vertices.
    ///
    /// Set `hasCycle` to true when supplying a cycle witness. The closing vertex is implicit.
    /// A witness with `hasCycle` set to false makes the result invalid.
    /// For a closed path including the exact edges, use `findCycle()` on the graph.
    @inlinable
    public init(sortedVertices: [Vertex], hasCycle: Bool = false, cycleVertices: [Vertex] = []) {
        self.sortedVertices = sortedVertices
        self.hasCycle = hasCycle
        self.cycleVertices = cycleVertices
    }

    /// Whether the result reports success and has no cycle witness.
    /// Use `verify(in:)` to check the order against a graph.
    public var isValid: Bool {
        !hasCycle && cycleVertices.isEmpty
    }
}

extension TopologicalSortResult.GenerationPlan: Sendable where Vertex: Sendable {}
extension TopologicalSortResult: Sendable where Vertex: Sendable {}

extension TopologicalSortResult: Equatable where Vertex: Equatable {
    @inlinable
    public static func == (lhs: TopologicalSortResult<Vertex>, rhs: TopologicalSortResult<Vertex>) -> Bool {
        lhs.sortedVertices == rhs.sortedVertices && lhs.hasCycle == rhs.hasCycle && lhs.cycleVertices == rhs.cycleVertices
    }
}

extension TopologicalSortResult: Hashable where Vertex: Hashable {
    @inlinable
    public func hash(into hasher: inout Hasher) {
        hasher.combine(sortedVertices)
        hasher.combine(hasCycle)
        hasher.combine(cycleVertices)
    }
}

extension TopologicalSortAlgorithm {
    /// Computes a topological order without observing algorithm events.
    @inlinable
    public func topologicalSort(in graph: Graph) -> TopologicalSortResult<Graph.VertexDescriptor> {
        topologicalSort(in: graph, observation: nil)
    }
}

// Built-in sorts can retain their input for a subsequent operation on the
// same graph. Custom strategies may return a previously computed order.
@usableFromInline
protocol ScansTopologicalInput: TopologicalSortAlgorithm where Graph: VertexListGraph {
    func topologicalSort<Input: IncidenceGraph & VertexListGraph>(
        in graph: Input,
        observation: AlgorithmObservation<Event>?,
        retaining: (Graph.VertexDescriptor, Graph.EdgeDescriptor) -> Void
    ) -> TopologicalSortResult<Graph.VertexDescriptor>
    where Input.VertexDescriptor == Graph.VertexDescriptor, Input.EdgeDescriptor == Graph.EdgeDescriptor
}

extension ObservedAlgorithm: ScansTopologicalInput where Base: ScansTopologicalInput {
    @usableFromInline
    func topologicalSort<Input: IncidenceGraph & VertexListGraph>(
        in graph: Input,
        observation: AlgorithmObservation<Event>?,
        retaining: (Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor) -> Void
    ) -> TopologicalSortResult<Base.Graph.VertexDescriptor>
    where Input.VertexDescriptor == Base.Graph.VertexDescriptor, Input.EdgeDescriptor == Base.Graph.EdgeDescriptor {
        base.topologicalSort(in: graph, observation: combinedObservation(observation), retaining: retaining)
    }
}
