/// A protocol for minimum spanning tree algorithms on undirected graphs.
///
/// On disconnected inputs the built-in graph-wide strategies span each component, including
/// isolated vertices. An explicit Prim start vertex selects just its component. Supply an
/// undirected view when a stored edge represents travel in both directions.
public protocol MinimumSpanningTreeAlgorithm<Graph, Weight>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable
    /// The weight type for edge costs.
    associatedtype Weight: AdditiveArithmetic & Comparable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Computes the minimum spanning tree of the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to find the MST for
    ///   - observation: An optional algorithm observation.
    /// - Returns: The minimum spanning tree result
    func minimumSpanningTree(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MinimumSpanningTree<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>
}

/// Represents the result of a minimum spanning tree computation.
public struct MinimumSpanningTree<Vertex: Hashable, Edge, Weight: AdditiveArithmetic & Comparable> {
    /// The edges in the minimum spanning tree.
    public let edges: [Edge]
    /// The total weight of the minimum spanning tree.
    public let totalWeight: Weight
    /// All covered vertices, including singleton trees with no selected edge.
    public let vertices: Set<Vertex>

    @usableFromInline let members: [Edge]

    /// Creates a new minimum spanning tree result.
    ///
    /// - Parameters:
    ///   - edges: The edges in the MST
    ///   - totalWeight: The total weight of the MST
    ///   - vertices: The vertices in the MST
    @inlinable
    public init(edges: [Edge], totalWeight: Weight, vertices: Set<Vertex>) {
        self.init(edges: edges, totalWeight: totalWeight, vertices: vertices, members: edges)
    }

    @usableFromInline
    init(edges: [Edge], totalWeight: Weight, vertices: Set<Vertex>, members: [Edge]) {
        self.members = members
        self.edges = edges
        self.totalWeight = totalWeight
        self.vertices = vertices
    }

    /// Checks if the MST contains a specific vertex.
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: True if the vertex is in the MST
    @inlinable
    public func contains(vertex: Vertex) -> Bool {
        vertices.contains(vertex)
    }

}

extension MinimumSpanningTree: Sendable where Vertex: Sendable, Edge: Sendable, Weight: Sendable {}

extension MinimumSpanningTree {
    /// The number of edges in the MST.
    @inlinable
    public var edgeCount: Int {
        edges.count
    }

    /// The number of vertices in the MST.
    @inlinable
    public var vertexCount: Int {
        vertices.count
    }
}

extension ObservedAlgorithm: MinimumSpanningTreeAlgorithm
where Base: MinimumSpanningTreeAlgorithm {
    public typealias Graph = Base.Graph
    public typealias Weight = Base.Weight

    @inlinable
    public func minimumSpanningTree(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> MinimumSpanningTree<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Weight> {
        withObservation(observation) { base, combined in base.minimumSpanningTree(in: graph, observation: combined) }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph {
    /// Computes the minimum spanning tree using the specified algorithm.
    /// For disconnected graphs, the built-in algorithms return a minimum spanning forest.
    ///
    /// - Parameter algorithm: The MST algorithm to use
    /// - Returns: The minimum spanning tree result
    @inlinable
    public func minimumSpanningTree<Weight: AdditiveArithmetic & Comparable>(
        using algorithm: some MinimumSpanningTreeAlgorithm<Self, Weight>
    ) -> MinimumSpanningTree<VertexDescriptor, EdgeDescriptor, Weight> {
        algorithm.minimumSpanningTree(in: self, observation: nil)
    }
}

// MARK: - Conditional Edge Comparison

extension MinimumSpanningTree where Edge: Equatable {
    /// Checks whether an edge belongs to the forest. Algorithms accept either incidence of an undirected edge.
    ///
    /// - Parameter edge: The edge to check
    /// - Returns: True if the edge is in the MST
    @inlinable
    public func contains(edge: Edge) -> Bool {
        members.contains(edge)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension IncidenceGraph where Self: EdgeListGraph & VertexListGraph, VertexDescriptor: Hashable {
        /// Finds the minimum spanning tree using Kruskal's algorithm as the default.
        /// This is a well-known and efficient algorithm for finding MSTs.
        ///
        /// - Parameter weight: The cost definition for edge weights
        /// - Returns: The minimum spanning tree result
        @inlinable
        public func minimumSpanningTree<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumSpanningTree<VertexDescriptor, EdgeDescriptor, Weight> {
            minimumSpanningTree(using: .kruskal(weight: weight))
        }
    }
#endif

extension MinimumSpanningTreeAlgorithm {
    /// Computes a minimum spanning tree without observing algorithm events.
    @inlinable
    public func minimumSpanningTree(
        in graph: Graph
    ) -> MinimumSpanningTree<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
        minimumSpanningTree(in: graph, observation: nil)
    }
}
