#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct LexicographicProductCancellationTests {
        @MainActor
        @Test(arguments: [false, true])
        func cancelledConstructionLeavesAnEmptyProduct(checkedLeft: Bool) async throws {
            let factor = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)]).indexingIncomingEdges()
            let checked = try factor.withTaskCancellation { $0 }

            func check<L: BidirectionalGraph & EdgeListGraph & VertexListGraph, R: BidirectionalGraph & EdgeListGraph & VertexListGraph>(
                _ left: L,
                _ right: R
            ) async throws where L.VertexDescriptor == Int, R.VertexDescriptor == Int {
                var saved: LexicographicProductGraph<L, R>?
                await Task { @MainActor in
                    withUnsafeCurrentTask { $0?.cancel() }
                    saved = LexicographicProductGraph(left: left, right: right)
                }.value

                let graph = try #require(saved)
                let start = Pair(0, 0)
                #expect(graph.vertexCount == 0)
                #expect(Array(graph.vertices()).isEmpty)
                #expect(graph.edgeCount == 0)
                #expect(Array(graph.edges()).isEmpty)
                #expect(graph.outDegree(of: start) == 0)
                #expect(Array(graph.outgoingEdges(of: start)).isEmpty)
                #expect(graph.inDegree(of: start) == 0)
                #expect(Array(graph.incomingEdges(of: start)).isEmpty)
                #expect(graph.edge(from: start, to: Pair(0, 1)) == nil)

                let fresh = LexicographicProductGraph(left: left, right: right)
                #expect(fresh.vertexCount == 9)
                #expect(fresh.edgeCount == 36)
                #expect(Array(fresh.edges()).count == fresh.edgeCount)
            }

            if checkedLeft {
                try await check(checked, factor)
            } else {
                try await check(factor, checked)
            }
        }
    }
#endif
