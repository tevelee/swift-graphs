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

extension LazyGraphQueries where Base.VertexDescriptor: Hashable {
    /// Yields weak components in the strategy's discovery order.
    @inlinable public func connectedComponents<A: WeakComponentSequenceAlgorithm<Base>>(
        using strategy: A
    ) -> LazyAlgorithmResults<[Base.VertexDescriptor], A.Event> {
        .init(strategy.weakComponents(in: graph))
    }

    /// Yields strong components in the strategy's completion order.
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
            AlgorithmResults { DepthFirstConnectedComponentsRun(on: graph).componentIterator(observation: $0) }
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
            AlgorithmResults { observation in
                guard var components = TarjanRun<Graph>.Components(graph: graph, observation: observation) else { return AnyIterator { nil } }
                return AnyIterator { components.next() }
            }
        }
    }

    extension LazyGraphQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
        /// DFS indexes incoming edges on first demand, then yields one weak component at a time.
        @inlinable public func connectedComponents() -> LazyAlgorithmResults<[Base.VertexDescriptor], DepthFirstConnectedComponents<Base>.Event> {
            connectedComponents(using: .dfs())
        }

        /// Tarjan yields each component after the components it leads to, even on
        /// bidirectional graphs where the collected default uses Kosaraju's opposite order.
        @inlinable public func stronglyConnectedComponents() -> LazyAlgorithmResults<[Base.VertexDescriptor], TarjanStronglyConnectedComponents<Base>.Event> {
            stronglyConnectedComponents(using: .tarjan())
        }
    }
#endif
