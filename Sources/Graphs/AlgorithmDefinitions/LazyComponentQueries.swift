/// A strategy that yields one weak component at a time, ignoring edge direction.
///
/// A complete traversal emits each vertex once, including isolated vertices
/// in groups of one. The Connectivity trait supplies `.dfs()` for
/// `graph.lazy.connectedComponents(using:)`.
public protocol WeakComponentSequenceAlgorithm<Graph>: AlgorithmObserving {
    /// The graph traversed by this strategy.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable

    /// The event type published by the traversal.
    associatedtype Event

    /// Returns an independent traversal for each iteration.
    func weakComponents(in graph: Graph) -> AlgorithmResults<[Graph.VertexDescriptor], Event>
}

/// A strategy that yields one group of mutually reachable vertices at a time.
///
/// A complete traversal emits each vertex once. The strategy determines
/// component order. The Connectivity trait supplies `.tarjan()` for
/// `graph.lazy.stronglyConnectedComponents(using:)`.
public protocol StrongComponentSequenceAlgorithm<Graph>: AlgorithmObserving {
    /// The graph traversed by this strategy.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable

    /// The event type published by the traversal.
    associatedtype Event

    /// Returns an independent traversal for each iteration.
    func strongComponents(in graph: Graph) -> AlgorithmResults<[Graph.VertexDescriptor], Event>
}

extension ObservedAlgorithm: WeakComponentSequenceAlgorithm where Base: WeakComponentSequenceAlgorithm {
    /// The graph traversed by the observed strategy.
    public typealias Graph = Base.Graph

    @inlinable public func weakComponents(in graph: Base.Graph) -> AlgorithmResults<[Base.Graph.VertexDescriptor], Event> {
        AlgorithmResults { later in
            base.weakComponents(in: graph).makeIterator(observation: combinedObservation(later))
        }
    }
}

extension ObservedAlgorithm: StrongComponentSequenceAlgorithm where Base: StrongComponentSequenceAlgorithm {
    /// The graph traversed by the observed strategy.
    public typealias Graph = Base.Graph

    @inlinable public func strongComponents(in graph: Base.Graph) -> AlgorithmResults<[Base.Graph.VertexDescriptor], Event> {
        AlgorithmResults { later in
            base.strongComponents(in: graph).makeIterator(observation: combinedObservation(later))
        }
    }
}

extension LazyGraphQueries where Base.VertexDescriptor: Hashable {
    /// Yields weak components in the strategy's discovery order.
    ///
    /// Each element is an array of vertices connected when edge direction
    /// is ignored. Use `graph.connectedComponents(using:)` for a collected
    /// result with membership lookups.
    @inlinable public func connectedComponents<A: WeakComponentSequenceAlgorithm<Base>>(
        using strategy: A
    ) -> LazyAlgorithmResults<[Base.VertexDescriptor], A.Event> {
        .init(strategy.weakComponents(in: graph))
    }

    /// Yields strong components in the strategy's completion order.
    ///
    /// Every vertex in an element can reach every other vertex in that
    /// element by following outgoing edges. Use `graph.stronglyConnectedComponents(using:)`
    /// for a collected result with membership lookups.
    @inlinable public func stronglyConnectedComponents<A: StrongComponentSequenceAlgorithm<Base>>(
        using strategy: A
    ) -> LazyAlgorithmResults<[Base.VertexDescriptor], A.Event> {
        .init(strategy.strongComponents(in: graph))
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension WeakComponentSequenceAlgorithm where Self: ConnectedComponentsAlgorithm {
        /// Creates a depth-first traversal of weak components.
        @inlinable public static func dfs<Graph>() -> Self where Self == DepthFirstConnectedComponents<Graph> {
            .init()
        }
    }

    extension DepthFirstConnectedComponents: WeakComponentSequenceAlgorithm {
        @inlinable public func weakComponents(in graph: Graph) -> AlgorithmResults<[Graph.VertexDescriptor], Event> {
            graph.weakComponentSequence()
        }
    }

    extension StrongComponentSequenceAlgorithm where Self: StronglyConnectedComponentsAlgorithm {
        /// Creates Tarjan's traversal of strongly connected components.
        @inlinable public static func tarjan<Graph>() -> Self where Self == TarjanStronglyConnectedComponents<Graph> {
            .init()
        }
    }

    extension TarjanStronglyConnectedComponents: StrongComponentSequenceAlgorithm {
        @inlinable public func strongComponents(in graph: Graph) -> AlgorithmResults<[Graph.VertexDescriptor], Event> {
            graph.strongComponentSequence()
        }
    }

    extension LazyGraphQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
        /// Yields one weak component at a time using depth-first search.
        ///
        /// The first request indexes incoming edges across the graph, even
        /// if you stop after one component. For example,
        /// `graph.lazy.connectedComponents().first { $0.contains(start) }`
        /// finds the group containing `start` while ignoring edge direction.
        @inlinable public func connectedComponents() -> LazyAlgorithmResults<[Base.VertexDescriptor], DepthFirstConnectedComponents<Base>.Event> {
            connectedComponents(using: .dfs())
        }

        /// Yields groups of mutually reachable vertices in reverse topological order.
        ///
        /// Tarjan finishes each component after the components it leads to.
        /// The collected default on a bidirectional graph uses Kosaraju's
        /// opposite order. Choose `graph.stronglyConnectedComponents(using: .tarjan())`
        /// to collect in the same order. See <doc:LazyQueries>.
        @inlinable public func stronglyConnectedComponents() -> LazyAlgorithmResults<[Base.VertexDescriptor], TarjanStronglyConnectedComponents<Base>.Event> {
            stronglyConnectedComponents(using: .tarjan())
        }
    }
#endif
