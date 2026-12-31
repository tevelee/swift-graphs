#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension ComponentQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
        /// Yields one weak component at a time. DFS indexes incoming edges once on the first request.
        /// Each new iterator starts a fresh traversal.
        @inlinable public func weakSequence() -> AlgorithmResults<[Base.VertexDescriptor], DepthFirstConnectedComponents<Base>.Event> {
            AlgorithmResults { DepthFirstConnectedComponentsRun(on: graph).componentIterator(observation: $0) }
        }

        /// Yields each strongly connected component as Tarjan finishes it, in reverse topological order.
        /// Each new iterator starts a fresh traversal.
        @inlinable public func strongSequence() -> AlgorithmResults<[Base.VertexDescriptor], TarjanStronglyConnectedComponents<Base>.Event> {
            AlgorithmResults { observation in
                guard var components = TarjanRun<Base>.Components(graph: graph, observation: observation) else { return AnyIterator { nil } }
                return AnyIterator { components.next() }
            }
        }
    }
#endif

/// A clique strategy that yields one maximal clique at a time.
///
/// Custom strategies can stream and collect cliques directly in Core.
/// Enable Advanced for Bron–Kerbosch and the graph's clique queries.
public protocol MaximalCliqueSequenceAlgorithm<Graph>: CliqueDetectionAlgorithm {
    /// Returns a fresh search on each iteration.
    func maximalCliques(in graph: Graph) -> AlgorithmResults<[Graph.VertexDescriptor], Event>
}

extension MaximalCliqueSequenceAlgorithm {
    /// Collects the stream in discovery order, forwarding events to the caller.
    /// Implement only `maximalCliques(in:)` unless the strategy can collect more efficiently.
    /// A cancellation-aware graph discards the collected prefix on interruption.
    @inlinable
    public func cliques(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> CliqueDetectionResult<Graph.VertexDescriptor> {
        let cancellation = GraphCancellation(Graph.self)
        let groups = cancellation.collected(maximalCliques(in: graph).makeIterator(observation: observation))
        return cancellation.checkedRead(CliqueDetectionResult(cliques: groups)) ?? CliqueDetectionResult(cliques: [])
    }
}

extension ObservedAlgorithm: MaximalCliqueSequenceAlgorithm where Base: MaximalCliqueSequenceAlgorithm {
    /// Forwards strategy observers before sequence observers.
    @inlinable
    public func maximalCliques(in graph: Base.Graph) -> AlgorithmResults<[Base.Graph.VertexDescriptor], Event> {
        AlgorithmResults { later in
            base.maximalCliques(in: graph).makeIterator(observation: combinedObservation(later))
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Indexes adjacency on the first request, then resumes Bron–Kerbosch at each maximal clique.
        /// The first clique need not be the largest. Edges connect their endpoints in either direction.
        @inlinable public func maximalCliques() -> AlgorithmResults<[VertexDescriptor], BronKerbosch<Self>.Event> {
            maximalCliques(using: .bronKerbosch())
        }
    }
#endif
