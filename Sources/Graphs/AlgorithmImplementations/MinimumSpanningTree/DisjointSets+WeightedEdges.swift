#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension DisjointSets {
        /// Resolve descriptors and weights once, before sorting or running merge rounds.
        @inlinable
        func weightedEdges<G: IncidenceGraph, W>(
            in graph: G,
            weight: CostDefinition<G, W>,
            reverseRows: inout [Vertex: [G.EdgeDescriptor]]?,
            examining: @escaping (G.EdgeDescriptor) -> Void = { _ in }
        ) -> [(edge: G.EdgeDescriptor, source: Int, destination: Int, weight: W)] where G.VertexDescriptor == Vertex {
            let cancellation = GraphCancellation(G.self)
            guard !cancellation.hasRunOut else { return [] }
            var result: [(edge: G.EdgeDescriptor, source: Int, destination: Int, weight: W)] = []
            func addListed(_ edge: G.EdgeDescriptor) {
                examining(edge)
                guard !cancellation.hasRunOut, let start = graph.source(of: edge), !cancellation.hasRunOut,
                    let source = indices[start], !cancellation.hasRunOut,
                    let end = graph.destination(of: edge), !cancellation.hasRunOut,
                    let destination = indices[end], !cancellation.hasRunOut
                else { return }
                result.append((edge, source, destination, weight.costToExplore(edge, graph)))
            }
            // Keep the original order and representative of every listed edge, including ties.
            func capture<List: EdgeListGraph>(_ list: List) -> Bool {
                guard let visit = addListed as? (List.EdgeDescriptor) -> Void else { return false }
                let edges = list.edges()
                if !cancellation.hasRunOut { result.reserveCapacity(edges.underestimatedCount) }
                cancellation.forEach(edges, visit)
                return true
            }
            if let list = graph as? any EdgeListGraph, capture(list) {
                return cancellation.hasRunOut ? [] : result
            }

            // In a symmetric graph the earlier row supplies every parallel link.
            // Loops have both incidences in the same row. Only custom graphs without
            // an opposite operation need to save the later rows for the forest.
            let acceptLoop = graph.unusedUndirectedEdgeFilter()
            guard !cancellation.hasRunOut else { return [] }
            if acceptLoop != nil && graph.needsReverseIncidenceScan { reverseRows = [:] }
            cancellation.forEach(vertices.enumerated()) { source, vertex in
                cancellation.forEach(graph.outgoingEdges(of: vertex)) { edge in
                    guard let end = graph.destination(of: edge), !cancellation.hasRunOut,
                        let destination = indices[end], !cancellation.hasRunOut
                    else { return }
                    if let acceptLoop {
                        if source > destination {
                            reverseRows?[vertex, default: []].append(edge)
                            return
                        }
                        if source == destination, !acceptLoop(edge) { return }
                    }
                    guard !cancellation.hasRunOut else { return }
                    examining(edge)
                    guard !cancellation.hasRunOut else { return }
                    result.append((edge, source, destination, weight.costToExplore(edge, graph)))
                }
            }
            return cancellation.hasRunOut ? [] : result
        }
    }
#endif
