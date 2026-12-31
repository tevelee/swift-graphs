/// A strategy that yields one weak component at a time.
public protocol WeakComponentSequenceAlgorithm<Graph>: AlgorithmObserving {
    /// The graph traversed by this strategy.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable

    /// The event type published by the traversal.
    associatedtype Event

    /// Returns an independent traversal for each iteration.
    func weakComponents(in graph: Graph) -> AlgorithmResults<[Graph.VertexDescriptor], Event>
}

/// A strategy that yields one strongly connected component at a time.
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

/// Queries that yield the vertices of each component as the strategy finishes it.
///
/// The Connectivity trait supplies DFS for weak components and Tarjan for strong
/// components. Use `graph.lazy.components.strong().first { $0.contains(vertex) }`
/// to stop at the group containing a vertex. For repeated membership checks,
/// keep the partition from `graph.components.strong()`. See <doc:LazyQueries>.
public struct LazyComponentQueries<Base: IncidenceGraph> where Base.VertexDescriptor: Hashable {
    @usableFromInline let graph: Base

    @inlinable init(_ graph: Base) { self.graph = graph }

    /// Yields weak components in the strategy's discovery order.
    @inlinable public func weak<A: WeakComponentSequenceAlgorithm<Base>>(
        using strategy: A
    ) -> LazyAlgorithmResults<[Base.VertexDescriptor], A.Event> {
        .init(strategy.weakComponents(in: graph))
    }

    /// Yields strong components in the strategy's completion order.
    @inlinable public func strong<A: StrongComponentSequenceAlgorithm<Base>>(
        using strategy: A
    ) -> LazyAlgorithmResults<[Base.VertexDescriptor], A.Event> {
        .init(strategy.strongComponents(in: graph))
    }
}

extension LazyComponentQueries: Sendable where Base: Sendable {}

extension LazyGraphQueries where Base.VertexDescriptor: Hashable {
    /// Selects weak or strong component streams.
    @inlinable public var components: LazyComponentQueries<Base> { .init(graph) }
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
            graph.components.weakSequence()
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
            graph.components.strongSequence()
        }
    }

    extension LazyComponentQueries where Base: VertexListGraph {
        /// DFS indexes incoming edges on first demand, then yields one weak component at a time.
        @inlinable public func weak() -> LazyAlgorithmResults<[Base.VertexDescriptor], DepthFirstConnectedComponents<Base>.Event> {
            weak(using: .dfs())
        }

        /// Tarjan yields each component after the components it leads to, even on
        /// bidirectional graphs where the collected default uses Kosaraju's opposite order.
        @inlinable public func strong() -> LazyAlgorithmResults<[Base.VertexDescriptor], TarjanStronglyConnectedComponents<Base>.Event> {
            strong(using: .tarjan())
        }
    }
#endif
