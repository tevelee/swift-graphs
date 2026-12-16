extension ShortestPathUntilAlgorithm {
    /// Supplies a default goal for subsequent path and distance queries.
    ///
    /// The most recent goal wins. An explicit `to:` or `until:` on a graph
    /// operation takes precedence over this default.
    public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> WithGoal<Self, Graph> {
        WithGoal(base: self, isGoal: isGoal)
    }
}

// Prefer the single-path spelling when a strategy supports several operations.
// Each overload preserves the same concrete base and event type.
extension ShortestDistanceAlgorithm {
    /// Supplies a default goal for minimum-distance queries.
    @_disfavoredOverload
    public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> WithGoal<Self, Graph> {
        WithGoal(base: self, isGoal: isGoal)
    }
}

extension AllShortestPathsUntilAlgorithm {
    /// Supplies a default goal for finding all tied routes.
    @_disfavoredOverload
    public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> WithGoal<Self, Graph> {
        WithGoal(base: self, isGoal: isGoal)
    }
}

extension AllShortestPathsUntilAlgorithm where Self: ShortestDistanceAlgorithm {
    /// Supplies one goal for both minimum distances and tied routes.
    @_disfavoredOverload
    public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> WithGoal<Self, Graph> {
        WithGoal(base: self, isGoal: isGoal)
    }
}

/// A strategy with a default goal for calls that omit the destination.
public protocol HasSearchGoal<GoalVertex> {
    /// The vertex tested by the predicate.
    associatedtype GoalVertex
    /// The condition used when the caller supplies no explicit goal.
    var isGoal: (GoalVertex) -> Bool { get }
}

/// A reusable strategy with a goal attached by `until(_:)`.
public struct WithGoal<Base: AlgorithmObserving, Graph: IncidenceGraph>: HasSearchGoal, AlgorithmObserving {
    public typealias Event = Base.Event
    let base: Base
    /// The default goal for this strategy.
    public let isGoal: (Graph.VertexDescriptor) -> Bool

    /// Replaces the default goal while preserving the original strategy.
    public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> Self {
        Self(base: base, isGoal: isGoal)
    }
}

extension ObservedAlgorithm: HasSearchGoal where Base: HasSearchGoal {
    /// Observing a search preserves its goal.
    public var isGoal: (Base.GoalVertex) -> Bool { base.isGoal }
}

extension IncidenceGraph {
    /// Finds a shortest path to a vertex matching the strategy's goal.
    public func shortestPath<A: ShortestPathUntilAlgorithm & HasSearchGoal>(
        from source: VertexDescriptor,
        using algorithm: A
    ) -> Path<VertexDescriptor, EdgeDescriptor>? where A.Graph == Self, A.GoalVertex == VertexDescriptor {
        shortestPath(from: source, until: algorithm.isGoal, using: algorithm)
    }

    /// Returns the minimum cost of reaching a vertex matching the strategy's goal.
    public func shortestDistance<A: ShortestDistanceAlgorithm & HasSearchGoal>(
        from source: VertexDescriptor,
        using algorithm: A
    ) -> A.Distance? where A.Graph == Self, A.GoalVertex == VertexDescriptor {
        shortestDistance(from: source, until: algorithm.isGoal, using: algorithm)
    }

    /// Returns all minimum-cost paths to the closest matching vertices.
    public func allShortestPaths<A: AllShortestPathsUntilAlgorithm & HasSearchGoal>(
        from source: VertexDescriptor,
        using algorithm: A
    ) -> [Path<VertexDescriptor, EdgeDescriptor>] where A.Graph == Self, A.GoalVertex == VertexDescriptor {
        allShortestPaths(from: source, until: algorithm.isGoal, using: algorithm)
    }
}

extension WithGoal: ShortestPathAlgorithm, ShortestPathUntilAlgorithm where Base: ShortestPathUntilAlgorithm<Graph> {
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        base.shortestPath(from: source, to: destination, in: graph, observation: observation)
    }

    public func shortestPath(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        base.shortestPath(from: source, until: condition, in: graph, observation: observation)
    }
}

extension WithGoal: ShortestDistanceAlgorithm where Base: ShortestDistanceAlgorithm, Base.Graph == Graph {
    public func shortestDistance(
        from source: Graph.VertexDescriptor,
        until condition: (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Base.Distance? {
        base.shortestDistance(from: source, until: condition, in: graph, observation: observation)
    }
}

extension WithGoal: AllShortestPathsAlgorithm, AllShortestPathsUntilAlgorithm where Base: AllShortestPathsUntilAlgorithm, Base.Graph == Graph {
    public typealias Weight = Base.Weight

    public func allShortestPaths(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> [Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
        base.allShortestPaths(from: source, to: destination, in: graph, observation: observation)
    }

    public func allShortestPaths(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> [Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
        base.allShortestPaths(from: source, until: condition, in: graph, observation: observation)
    }
}
