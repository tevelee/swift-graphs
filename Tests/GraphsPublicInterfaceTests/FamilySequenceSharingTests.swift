#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    import Graphs
    import Testing

    struct FamilySequenceSharingTests {
        @Test func workersCanReuseLazyListingsAndResumeTheirOwnIterators() async {
            await check(CompleteGraph(vertices: ["a", "b", "c"]), from: "b")
            await check(CompleteBipartiteGraph(leftCount: 2, rightCount: 3), from: 0)
            await check(CycleGraph(vertexCount: 5), from: 1)
            await check(HypercubeGraph(dimension: 3), from: 2)
            await check(LadderGraph(rungCount: 4), from: 1)
            await check(PathGraph(vertexCount: 5), from: 1)
            await check(PetersenGraph(), from: 0)
            await check(StarGraph(leafCount: 4), from: 0)
            await check(WheelGraph(spokeCount: 4), from: 0)
        }

        private func check<G: BidirectionalGraph & EdgeListGraph & AdjacencyGraph>(_ graph: G, from vertex: G.VertexDescriptor) async
        where
            G.VertexDescriptor: Sendable & Equatable, G.EdgeDescriptor: Sendable & Equatable,
            G.Edges: Sendable, G.Edges.Iterator: Sendable,
            G.OutgoingEdges: Sendable, G.OutgoingEdges.Iterator: Sendable,
            G.IncomingEdges: Sendable, G.IncomingEdges.Iterator: Sendable,
            G.AdjacentVertices: Sendable, G.AdjacentVertices.Iterator: Sendable
        {
            await check(graph.edges())
            await check(graph.outgoingEdges(of: vertex))
            await check(graph.incomingEdges(of: vertex))
            await check(graph.adjacentVertices(of: vertex))
        }

        private func check<S: Sequence & Sendable>(_ row: S) async where S.Iterator: Sendable, S.Element: Equatable & Sendable {
            var iterator = row.makeIterator()
            let first = iterator.next()
            let saved = iterator
            let worker = Task.detached { (Array(row), Array(IteratorSequence(saved))) }
            let rest = Array(IteratorSequence(iterator))
            let (all, resumed) = await worker.value
            #expect(first == all.first)
            #expect(rest == Array(all.dropFirst()))
            #expect(resumed == rest)
        }
    }
#endif
