#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @testable import Graphs
    import Testing

    struct FlowOperationCountTests {
        private struct Network: VertexListGraph, EdgeListGraph, IncidenceGraph {
            let listing = CountedSequence([0, 1, 2, 3])
            let arcs: [(Int, Int)]
            let edgeListing: CountedSequence<Int>

            init(arcs: [(Int, Int)] = [(0, 1), (1, 2)]) {
                self.arcs = arcs
                edgeListing = CountedSequence(Array(arcs.indices))
            }

            func vertices() -> CountedSequence<Int> { listing }
            var vertexCount: Int { listing.elements.count }
            var edgeCount: Int { arcs.count }
            func edges() -> CountedSequence<Int> { edgeListing }
            func outgoingEdges(of vertex: Int) -> [Int] { arcs.indices.filter { arcs[$0].0 == vertex } }
            func source(of edge: Int) -> Int? { arcs[edge].0 }
            func destination(of edge: Int) -> Int? { arcs[edge].1 }
        }

        @Test func reverseArcsTakePriorityOnlyForAnUndirectedRoad() {
            let pair = InlineGraph(edges: [(0, 1), (1, 0)])
            let road = WeightedGraph<Int, Int> { (0, 1, 1) }.undirected()
            let directed = ResidualNetwork(graph: pair, source: 0, sink: 1, capacityCost: .uniform(1))
            let undirected = ResidualNetwork(graph: road, source: 0, sink: 1, capacityCost: .uniform(1))

            // Both inputs supply two orientations. Only the road must undo flow before sending it back.
            #expect(!directed.isUndirected)
            #expect(undirected.isUndirected)
            #expect(directed.outgoingArcs(of: directed.source).map { directed.capacity[$0] } == [1, 0])
            #expect(undirected.outgoingArcs(of: undirected.source).map { undirected.capacity[$0] } == [0, 1])
        }

        @Test func residualRowsPreserveInterleavedArcOrder() {
            let graph = Network(arcs: [(1, 0), (0, 1), (1, 1), (1, 2), (1, 0)])
            let network = ResidualNetwork(graph: graph, source: 0, sink: 2, capacityCost: .uniform(1))
            #expect(graph.listing.consumedOnce)
            #expect(graph.edgeListing.consumedOnce)
            // A loop contributes both arcs to one row. The isolate has an empty final row.
            #expect(Array(network.outgoingArcs(of: 0)) == [1, 2, 9])
            #expect(Array(network.outgoingArcs(of: 1)) == [0, 3, 4, 5, 6, 8])
            #expect(Array(network.outgoingArcs(of: 2)) == [7])
            #expect(network.outgoingArcs(of: 3).isEmpty)
        }

        @Test func minimumCostUsesOriginalEdgeIDsAcrossInterleavedRows() {
            // The cheaper parallel edge is listed after the direct route and the opposite edge.
            let graph = Network(arcs: [(1, 2), (3, 1), (3, 2), (1, 3), (3, 1), (1, 1)])
            let costs = [2, 8, 7, 5, 1, 1]
            let result = graph.minimumCostFlow(
                from: 3,
                to: 2,
                capacity: .uniform(1),
                unitCost: .edge { costs[$0] }
            )
            #expect(graph.edgeListing.consumedOnce)
            #expect(result.flowValue == 2)
            #expect(result.totalCost == 10)
            #expect(graph.arcs.indices.map { result.flow(through: $0) } == [1, 0, 1, 0, 1, 0])
        }

        @Test func cutUsesTheOriginalVertexListingIncludingIsolates() {
            func check(_ algorithm: some MaximumFlowAlgorithm<Network, Int>) {
                let graph = Network()
                let result = graph.maximumFlow(from: 0, to: 2, using: algorithm)
                #expect(graph.listing.consumedOnce)
                #expect(graph.edgeListing.consumedOnce)
                #expect(result.flowValue == 1)
                #expect(result.sourceSideVertices == [0])
                #expect(result.sinkSideVertices == [1, 2, 3])
                #expect(result.cutEdges == [0])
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
