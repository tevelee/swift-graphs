extension ShortestPathUntilAlgorithm {
    /// Supplies a default goal for subsequent path and distance queries.
    ///
    /// The most recent goal wins. An explicit `to:` or `until:` on a graph
    /// operation takes precedence over this default.
    @inlinable
    public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> WithGoal<Self, Graph> {
        WithGoal(base: self, isGoal: isGoal)
    }
}

// Prefer the single-path spelling when a strategy supports several operations.
// Each overload preserves the same concrete base and event type.
extension ShortestDistanceAlgorithm {
    /// Supplies a default goal for minimum-distance queries.
    @_disfavoredOverload
    @inlinable
    public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> WithGoal<Self, Graph> {
        WithGoal(base: self, isGoal: isGoal)
    }
}

extension AllShortestPathsUntilAlgorithm {
    /// Supplies a default goal for finding all tied routes.
    @_disfavoredOverload
    @inlinable
    public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> WithGoal<Self, Graph> {
        WithGoal(base: self, isGoal: isGoal)
    }
}

extension AllShortestPathsUntilAlgorithm where Self: ShortestDistanceAlgorithm {
    /// Supplies one goal for both minimum distances and tied routes.
    @_disfavoredOverload
    @inlinable
    public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> WithGoal<Self, Graph> {
        WithGoal(base: self, isGoal: isGoal)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    // SourceKit can miss the protocol extensions after a factory call because
    // both point-query conformances depend on hashable vertices.
    extension Dijkstra where Graph.VertexDescriptor: Hashable {
        /// Sets a default goal for path and distance queries. An explicit `to:` or `until:` takes precedence.
        @inlinable
        public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> WithGoal<Self, Graph> {
            WithGoal(base: self, isGoal: isGoal)
        }
    }

    extension Dial where Graph.VertexDescriptor: Hashable {
        /// Sets a default goal for path and distance queries. An explicit `to:` or `until:` takes precedence.
        @inlinable
        public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> WithGoal<Self, Graph> {
            WithGoal(base: self, isGoal: isGoal)
        }
    }
#endif

/// A strategy with a default goal for calls that omit the destination.
public protocol HasSearchGoal<GoalVertex> {
    /// The vertex tested by the predicate.
    associatedtype GoalVertex
    /// The condition used when the caller supplies no explicit goal.
    var isGoal: (GoalVertex) -> Bool { get }
}

/// A strategy whose default goal can change without changing its type.
///
/// Use this constraint when storing the updated strategy in the same variable.
/// A strategy with a fixed goal can conform to ``HasSearchGoal`` alone.
public protocol ReplaceableSearchGoal<GoalVertex>: HasSearchGoal {
    /// Returns a copy with the new goal, preserving the strategy's configuration.
    func until(_ isGoal: @escaping (GoalVertex) -> Bool) -> Self
}

/// A reusable strategy with a goal attached by `until(_:)`.
public struct WithGoal<Base: AlgorithmObserving, Graph: IncidenceGraph>: ReplaceableSearchGoal, AlgorithmObserving {
    public typealias Event = Base.Event
    @usableFromInline let base: Base
    /// The default goal for this strategy.
    public let isGoal: (Graph.VertexDescriptor) -> Bool

    @inlinable
    init(base: Base, isGoal: @escaping (Graph.VertexDescriptor) -> Bool) {
        self.base = base
        self.isGoal = isGoal
    }

    /// Replaces the default goal while preserving the original strategy.
    @inlinable
    public func until(_ isGoal: @escaping (Graph.VertexDescriptor) -> Bool) -> Self {
        Self(base: base, isGoal: isGoal)
    }
}

extension ObservedAlgorithm: HasSearchGoal where Base: HasSearchGoal {
    /// Observing a search preserves its goal.
    @inlinable
    public var isGoal: (Base.GoalVertex) -> Bool { base.isGoal }
}

extension ObservedAlgorithm: ReplaceableSearchGoal where Base: ReplaceableSearchGoal {
    /// Replaces the wrapped strategy's goal while keeping all attached observers.
    @inlinable
    public func until(_ isGoal: @escaping (Base.GoalVertex) -> Bool) -> Self {
        configuring { $0.until(isGoal) }
    }
}

extension IncidenceGraph {
    /// Finds a shortest path to a vertex matching the strategy's goal.
    @inlinable
    public func shortestPath<A: ShortestPathUntilAlgorithm & HasSearchGoal>(
        from source: VertexDescriptor,
        using algorithm: A
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? where A.Graph == Self, A.GoalVertex == VertexDescriptor {
        shortestPath(from: source, until: algorithm.isGoal, using: algorithm)
    }

    /// Returns the minimum cost of reaching a vertex matching the strategy's goal.
    @inlinable
    public func shortestDistance<A: ShortestDistanceAlgorithm & HasSearchGoal>(
        from source: VertexDescriptor,
        using algorithm: A
    ) -> A.Distance? where A.Graph == Self, A.GoalVertex == VertexDescriptor {
        shortestDistance(from: source, until: algorithm.isGoal, using: algorithm)
    }

    /// Returns all minimum-cost paths to the closest matching vertices.
    @inlinable
    public func allShortestPaths<A: AllShortestPathsUntilAlgorithm & HasSearchGoal>(
        from source: VertexDescriptor,
        using algorithm: A
    ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] where A.Graph == Self, A.GoalVertex == VertexDescriptor {
        allShortestPaths(from: source, until: algorithm.isGoal, using: algorithm)
    }
}

extension WithGoal: ShortestPathAlgorithm, ShortestPathUntilAlgorithm where Base: ShortestPathUntilAlgorithm<Graph> {
    @inlinable
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        base.shortestPath(from: source, to: destination, in: graph, observation: observation)
    }

    @inlinable
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        base.shortestPath(from: source, until: condition, in: graph, observation: observation)
    }
}

extension WithGoal: ShortestDistanceAlgorithm where Base: ShortestDistanceAlgorithm, Base.Graph == Graph {
    @inlinable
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

    @inlinable
    public func allShortestPaths(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
        base.allShortestPaths(from: source, to: destination, in: graph, observation: observation)
    }

    @inlinable
    public func allShortestPaths(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
        base.allShortestPaths(from: source, until: condition, in: graph, observation: observation)
    }
}

extension WithGoal: ShortestPathSequenceAlgorithm
where Base: AllShortestPathsUntilAlgorithm & ShortestPathSequenceAlgorithm, Base.Graph == Graph {
    /// Streams tied routes to the explicit destination, ignoring the default goal.
    @inlinable
    public func shortestPathSequence(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph
    ) -> AlgorithmResults<GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>, Event> {
        base.shortestPathSequence(from: source, to: destination, in: graph)
    }
}
