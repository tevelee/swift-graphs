#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension DisjointSets {
        /// Resolve descriptors and weights once, before sorting or running merge rounds.
        @inlinable
        func weightedEdges<G: IncidenceGraph & EdgeListGraph, W>(
            in graph: G,
            weight: CostDefinition<G, W>,
            examining: (G.EdgeDescriptor) -> Void = { _ in }
        ) -> [(edge: G.EdgeDescriptor, source: Int, destination: Int, weight: W)] where G.VertexDescriptor == Vertex {
            let edges = graph.edges()
            var result: [(edge: G.EdgeDescriptor, source: Int, destination: Int, weight: W)] = []
            result.reserveCapacity(edges.underestimatedCount)
            for edge in edges {
                examining(edge)
                guard let start = graph.source(of: edge), let source = indices[start],
                    let end = graph.destination(of: edge), let destination = indices[end]
                else { continue }
                result.append((edge, source, destination, weight.costToExplore(edge, graph)))
            }
            return result
        }
    }
#endif
