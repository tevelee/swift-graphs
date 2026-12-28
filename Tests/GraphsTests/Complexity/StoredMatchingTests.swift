#if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
    @testable import Graphs
    import Testing

    struct StoredMatchingTests {
        @Test func edgeScanKeepsLiveDescriptorsInBothDirections() throws {
            try check(.ordered())
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                try check(.coo())
            #endif
        }

        private func check<Store: ScannedEdgeStorage>(_ storage: Store) throws where Store.Vertex == OrderedVertexStorage.Vertex {
            var graph = BipartiteAdjacencyList.with(edges: storage)
            let a = graph.addVertex(to: .left)
            let b = graph.addVertex(to: .left)
            let x = graph.addVertex(to: .right)
            let y = graph.addVertex(to: .right)
            func add(_ source: Store.Vertex, _ destination: Store.Vertex) throws -> Store.Edge {
                let edge = graph.addEdge(from: source, to: destination)
                return try #require(edge)
            }
            let removed = try add(a, y)
            let first = try add(x, a)
            let second = try add(b, y)
            graph.remove(edge: removed)
            let scan = try #require(graph.storedEdgeScan)
            var seen: [Store.Edge] = []
            try scan { edge, source, destination in
                seen.append(edge)
                #expect(source == graph.source(of: edge))
                #expect(destination == graph.destination(of: edge))
            }
            #expect(seen == [first, second])
            let full = try #require(MatchingResult(matchingEdges: [first, second], in: graph))
            #expect(try full.verify(in: graph) == [a, b])
            let partial = try #require(MatchingResult(matchingEdges: [first], in: graph))
            #expect(throws: VerificationError.augmentingPath) { try partial.verify(in: graph) }

            // Refill a gap, then remove the selected parallel edge.
            let alternative = try add(x, a)
            graph.remove(edge: first)
            #expect(throws: VerificationError.invalidMatching) { try full.verify(in: graph) }
            graph.remove(edge: second)
            let remaining = try #require(MatchingResult(matchingEdges: [alternative], in: graph))
            #expect(try remaining.verify(in: graph) == [a])
        }
    }
#endif
