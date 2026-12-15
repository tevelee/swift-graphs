#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Yields one weak component at a time. DFS indexes incoming edges once on the first request.
        /// Each new iterator starts a fresh traversal.
        @inlinable public func weakComponentSequence() -> AlgorithmResults<[VertexDescriptor], DFSConnectedComponents<Self>.Event> {
            AlgorithmResults { DFSConnectedComponents(on: self).componentIterator(observation: $0) }
        }

        /// Yields each strongly connected component as Tarjan finishes it, in reverse topological order.
        /// Each new iterator starts a fresh traversal.
        @inlinable public func strongComponentSequence() -> AlgorithmResults<[VertexDescriptor], Tarjan<Self>.Event> {
            AlgorithmResults { observation in
                var components = Tarjan<Self>.Components(graph: self, observation: observation)
                return AnyIterator { components.next() }
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Indexes adjacency on the first request, then resumes Bron–Kerbosch at each maximal clique.
        /// The first clique need not be the largest. Edges connect their endpoints in either direction.
        @inlinable public func maximalCliques() -> AlgorithmResults<[VertexDescriptor], BronKerboschCliqueDetection<Self>.Event> {
            AlgorithmResults { BronKerboschCliqueDetection(on: self).cliqueIterator(observation: $0) }
        }
    }
#endif
