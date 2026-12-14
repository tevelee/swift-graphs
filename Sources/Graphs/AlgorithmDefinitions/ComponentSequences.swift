#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Yields one weak component at a time. DFS indexes incoming edges once on the first request.
        public func weakComponents() -> AlgorithmResults<[VertexDescriptor], DFSConnectedComponents<Self>.Event> {
            AlgorithmResults { DFSConnectedComponents(on: self).componentIterator(observation: $0) }
        }

        /// Yields each strongly connected component as Tarjan finishes it, in reverse topological order.
        public func strongComponents() -> AlgorithmResults<[VertexDescriptor], Tarjan<Self>.Event> {
            AlgorithmResults { Tarjan(on: self).componentIterator(observation: $0) }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Indexes adjacency on the first request, then resumes Bron–Kerbosch at each maximal clique.
        /// The first clique need not be the largest. Edges connect their endpoints in either direction.
        public func maximalCliques() -> AlgorithmResults<[VertexDescriptor], BronKerboschCliqueDetection<Self>.Event> {
            AlgorithmResults { BronKerboschCliqueDetection(on: self).cliqueIterator(observation: $0) }
        }
    }
#endif
