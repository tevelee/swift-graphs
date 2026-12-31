import OrderedCollections

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Yields one weak component at a time. DFS indexes incoming edges once on the first request.
        /// Each new iterator starts a fresh traversal.
        @inlinable public func connectedComponentSequence() -> AlgorithmResults<[VertexDescriptor], DepthFirstConnectedComponents<Self>.Event> {
            AlgorithmResults { DepthFirstConnectedComponentsRun(on: self).componentIterator(observation: $0) }
        }

        /// Yields each strongly connected component as Tarjan finishes it, in reverse topological order.
        /// Each new iterator starts a fresh traversal.
        @inlinable public func stronglyConnectedComponentSequence() -> AlgorithmResults<[VertexDescriptor], TarjanStronglyConnectedComponents<Self>.Event> {
            AlgorithmResults { observation in
                guard var components = TarjanRun<Self>.Components(graph: self, observation: observation) else { return AnyIterator { nil } }
                return AnyIterator { components.next() }
            }
        }
    }
#endif

/// A clique strategy that yields one maximal clique at a time.
///
/// Custom strategies can stream and collect cliques directly in Core.
/// Enable Cliques for Bron–Kerbosch and the graph's clique queries.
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
        guard cancellation.enabled else {
            return CliqueDetectionResult(cliques: Array(maximalCliques(in: graph).makeIterator(observation: observation)))
        }

        // Hashing or comparing members can cancel the task. Finish checking
        // one clique before asking a custom strategy for the next one.
        var groups: [[Graph.VertexDescriptor]] = []
        cancellation.forEach(maximalCliques(in: graph).makeIterator(observation: observation)) { group in
            guard group.count > 1 else {
                groups.append(group)
                return
            }
            // A growing table can rehash earlier members after one of them
            // cancels the task. The stream already supplies a sized array.
            var members = OrderedSet<Graph.VertexDescriptor>(minimumCapacity: group.count)
            for member in group {
                guard !cancellation.hasRunOut else { return }
                members.append(member)
            }
            guard !cancellation.hasRunOut else { return }
            groups.append(members.count == group.count ? group : members.elements)
        }
        return CliqueDetectionResult(distinctMembers: cancellation.hasRunOut ? [] : groups)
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

#if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Indexes adjacency on the first request, then resumes Bron–Kerbosch at each maximal clique.
        /// The first clique need not be the largest. Edges connect their endpoints in either direction.
        @inlinable public func maximalCliques() -> AlgorithmResults<[VertexDescriptor], BronKerbosch<Self>.Event> {
            maximalCliques(using: .bronKerbosch())
        }
    }
#endif
