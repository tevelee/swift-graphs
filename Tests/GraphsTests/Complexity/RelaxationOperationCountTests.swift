#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct RelaxationOperationCountTests {
        // Each stored road has one representative and a separately priced reverse incidence.
        private struct Roads: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
            let listing = CountedSequence([0, 1, 2, 3])
            let rows = [CountedSequence([0]), CountedSequence([1, 2]), CountedSequence([3]), CountedSequence<Int>([])]
            func vertices() -> CountedSequence<Int> { listing }
            var vertexCount: Int { listing.elements.count }
            func edges() -> [Int] { [0, 2] }
            func outgoingEdges(of vertex: Int) -> CountedSequence<Int> { rows[vertex] }
            func outDegree(of vertex: Int) -> Int { rows[vertex].elements.count }
            func source(of edge: Int) -> Int? { (edge + 1) / 2 }
            func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
            func edgeIdentity(of edge: Int) -> Int { edge / 2 }
        }

        @Test func bellmanFordUsesBothOrientationsFromOneListing() {
            let graph = Roads()
            let costs = [7, -2, 5, 1]
            let result = graph.shortestPaths(from: 2, using: .bellmanFord(weight: .edge { costs[$0] }))
            #expect(!result.hasNegativeCycle)
            #expect(result.distance(to: 0) == .finite(-1))
            #expect(result.distance(to: 3) == .infinite)
            #expect(result.path(to: 0, in: graph)?.edges == [3, 1])
            #expect(graph.listing.consumedOnce)
            for row in graph.rows { #expect(row.consumedOnce) }
        }

        @Test func filteredBellmanFordDoesNotRecountVerticesToBoundRelaxations() {
            var graph = InlineGraph(edges: [(1, 0), (2, 1), (3, 2)])
            _ = graph.addVertex(4)
            var checks = 0
            let filtered = graph.filterVertices { vertex in
                if vertex == 4 { checks += 1 }
                return true
            }
            let result = filtered.shortestPaths(from: 3, using: .bellmanFord(weight: .uniform(-1)))
            #expect(result.distance(to: 0) == .finite(-3))
            // The isolate is checked only when listing vertices.
            #expect(checks == 1)
        }
    }
#endif
