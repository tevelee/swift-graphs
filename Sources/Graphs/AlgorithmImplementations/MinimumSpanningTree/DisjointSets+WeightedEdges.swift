#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension DisjointSets {
        /// Resolve descriptors and weights once, before sorting or running merge rounds.
        @inlinable
        func weightedEdges<G: IncidenceGraph & EdgeListGraph, W>(
            in graph: G,
            weight: CostDefinition<G, W>,
            examining: (G.EdgeDescriptor) -> Void = { _ in }
        ) -> [(edge: G.EdgeDescriptor, source: Int, destination: Int, weight: W)] where G.VertexDescriptor == Vertex {
            let cancellation = GraphCancellation(G.self)
            guard !cancellation.hasRunOut else { return [] }
            let edges = graph.edges()
            var result: [(edge: G.EdgeDescriptor, source: Int, destination: Int, weight: W)] = []
            result.reserveCapacity(edges.underestimatedCount)
            for edge in edges {
                guard !cancellation.hasRunOut else { return [] }
                examining(edge)
                guard !cancellation.hasRunOut else { return [] }
                guard let start = graph.source(of: edge), !cancellation.hasRunOut,
                    let source = indices[start], !cancellation.hasRunOut,
                    let end = graph.destination(of: edge), !cancellation.hasRunOut,
                    let destination = indices[end], !cancellation.hasRunOut
                else { continue }
                result.append((edge, source, destination, weight.costToExplore(edge, graph)))
            }
            return cancellation.hasRunOut ? [] : result
        }
    }
#endif
