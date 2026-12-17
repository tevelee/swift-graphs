#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct FlowOperationCountTests {
        private struct Network: VertexListGraph, EdgeListGraph, IncidenceGraph {
            let listing = CountedSequence([0, 1, 2, 3])
            let arcs = [(0, 1), (1, 2)]

            func vertices() -> CountedSequence<Int> { listing }
            var vertexCount: Int { listing.elements.count }
            func edges() -> Range<Int> { arcs.indices }
            func outgoingEdges(of vertex: Int) -> [Int] { arcs.indices.filter { arcs[$0].0 == vertex } }
            func source(of edge: Int) -> Int? { arcs[edge].0 }
            func destination(of edge: Int) -> Int? { arcs[edge].1 }
        }

        @Test func cutUsesTheOriginalVertexListingIncludingIsolates() {
            func check(_ algorithm: some MaxFlowAlgorithm<Network, Int>) {
                let graph = Network()
                let result = graph.maximumFlow(from: 0, to: 2, using: algorithm)
                #expect(graph.listing.consumedOnce)
                #expect(result.flowValue == 1)
                #expect(result.sourceSideVertices == [0])
                #expect(result.sinkSideVertices == [1, 2, 3])
                #expect(result.minCutEdges == [0])
            }
            check(.edmondsKarp(capacity: .uniform(1)))
            check(.fordFulkerson(capacity: .uniform(1)))
            check(.dinic(capacity: .uniform(1)))
        }

        @Test func anUnlistedSinkDoesNotEnterTheCutPartition() {
            let graph = Network()
            let result = graph.maximumFlow(from: 0, to: 9, using: .dinic(capacity: .uniform(1)))
            #expect(graph.listing.consumedOnce)
            #expect(result.flowValue == 0)
            #expect(result.sourceSideVertices == [0, 1, 2])
            #expect(result.sinkSideVertices == [3])
        }
    }
#endif
