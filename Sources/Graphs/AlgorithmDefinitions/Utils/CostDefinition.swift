/// A definition of how to compute the cost of exploring an edge.
///
/// This type encapsulates the logic for determining the cost (weight) of an edge
/// in a graph, which is used by shortest path algorithms and other cost-based
/// graph algorithms.
public struct CostDefinition<Graph: Graphs.Graph, Cost> {
    /// A function that computes the cost of exploring an edge.
    public let costToExplore: (Graph.EdgeDescriptor, Graph) -> Cost

    // Binding a cost back to a graph must preserve the input map's cache policy.
    // Only the memoized map checks it. Evaluating an edge needs no extra work.
    @usableFromInline let canMemoize: (() -> Bool)?

    @inlinable
    init(canMemoize: (() -> Bool)?, costToExplore: @escaping (Graph.EdgeDescriptor, Graph) -> Cost) {
        self.canMemoize = canMemoize
        self.costToExplore = costToExplore
    }

    /// Creates a new cost definition.
    ///
    /// - Parameter costToExplore: A function that computes the cost of an edge
    @inlinable
    public init(costToExplore: @escaping (Graph.EdgeDescriptor, Graph) -> Cost) {
        self.init(canMemoize: nil, costToExplore: costToExplore)
    }
}

extension CostDefinition {
    /// Reuse a base cost when a view preserves the original edge descriptors.
    @inlinable
    func lifted<View: Graphs.Graph>(through base: @escaping (View) -> Graph) -> CostDefinition<View, Cost>
    where View.EdgeDescriptor == Graph.EdgeDescriptor {
        .init(canMemoize: canMemoize) { [costToExplore] edge, view in costToExplore(edge, base(view)) }
    }

    /// Reads the edge descriptor with a closure or key path, as in `.edge(\.minutes)`. For a field of the stored value, use `.value(\.minutes)`.
    @inlinable
    public static func edge(_ cost: @escaping (Graph.EdgeDescriptor) -> Cost) -> Self {
        .init { edge, _ in cost(edge) }
    }

    /// Reads each edge's cost from the supplied property map.
    @inlinable
    public static func map(_ costs: some PropertyMap<Graph.EdgeDescriptor, Cost>) -> Self {
        .init(canMemoize: costs.memoizationCheck) { edge, _ in costs[edge] }
    }

    /// Creates a cost definition that returns a uniform cost for all edges.
    ///
    /// - Parameter value: The uniform cost value
    /// - Returns: A cost definition that returns the same cost for all edges
    @inlinable
    public static func uniform(_ value: Cost) -> Self {
        .init { _, _ in value }
    }
}

extension CostDefinition {
    /// Marks costs of a signed type as nonnegative, for strategies that require a ``NonnegativeWeight``.
    ///
    /// ```swift
    /// graph.shortestPath(from: home, to: office, using: .dijkstra(weight: .nonnegative(.property(\.minutes))))
    /// ```
    ///
    /// - Precondition: Each cost is zero or more. A negative cost stops the program when a search reads it. A search that reaches its
    ///   goal first does not read the remaining costs, and can then return a wrong route. To check every cost, store
    ///   ``Nonnegative`` values on the edges.
    @inlinable
    public static func nonnegative<Value>(_ cost: CostDefinition<Graph, Value>) -> Self where Cost == Nonnegative<Value> {
        .init(canMemoize: cost.canMemoize) { [read = cost.costToExplore] edge, graph in Nonnegative(read(edge, graph)) }
    }
}

extension CostDefinition where Graph.EdgeDescriptor: Hashable {
    /// Reads costs from a dictionary, using `fallback` for edges without an entry.
    @inlinable
    public static func map(_ costs: [Graph.EdgeDescriptor: Cost], default fallback: Cost) -> Self {
        .map(DictionaryPropertyMap(costs, defaultValue: fallback))
    }
}

extension CostDefinition where Cost == UInt {
    /// Supplies `UInt(1)` for every edge, even on graphs without stored values. Use `.uniform(…)` for a different constant.
    @inlinable
    public static var unit: Self {
        .uniform(1)
    }
}

extension CostDefinition where Graph: EdgePropertyGraph {
    /// Reads the edge property identified by the key from the graph being queried.
    @inlinable
    public static func property<P: EdgeProperty>(_ key: P.Type) -> Self where Cost == P.Value {
        .property { $0[key] }
    }

    /// Creates a cost definition that extracts the cost from edge properties.
    ///
    /// - Parameter extract: A function that extracts the cost from edge properties
    /// - Returns: A cost definition that uses edge properties to determine cost
    @inlinable
    public static func property(_ extract: @escaping (Graph.EdgeProperties) -> Cost) -> Self {
        .init { edge, graph in
            extract(graph[edge])
        }
    }
}

extension CostDefinition {
    /// Reads a nonnegative cost directly from each edge, as in `.nonnegativeEdge(\.minutes)`.
    /// - Precondition: All costs are nonnegative. Only costs read by the algorithm are checked.
    @inlinable
    public static func nonnegativeEdge<Value>(_ extract: @escaping (Graph.EdgeDescriptor) -> Value) -> Self where Cost == Nonnegative<Value> {
        .nonnegative(.edge(extract))
    }
}

extension CostDefinition where Graph: EdgePropertyGraph {
    /// Reads a nonnegative edge cost by property key.
    /// - Precondition: All costs are nonnegative. Only costs read by the algorithm are checked.
    @inlinable
    public static func nonnegativeProperty<P: EdgeProperty>(_ key: P.Type) -> Self where Cost == Nonnegative<P.Value> {
        .nonnegative(.property(key))
    }

    /// Reads a nonnegative cost from the graph's edge properties.
    /// - Precondition: All costs are nonnegative. Only costs read by the algorithm are checked.
    @inlinable
    public static func nonnegativeProperty<Value>(_ extract: @escaping (Graph.EdgeProperties) -> Value) -> Self where Cost == Nonnegative<Value> {
        .nonnegative(.property(extract))
    }
}
