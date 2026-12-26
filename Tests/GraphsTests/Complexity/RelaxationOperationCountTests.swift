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

        @Test func checkingANegativeCycleReusesTheExaminedCost() {
            let graph = InlineGraph(edges: [(0, 0), (0, 0)])
            var reads = 0
            let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, Double>.edge { _ in
                reads += 1
                return -1
            }
            let result = graph.shortestPaths(from: 0, using: .bellmanFord(weight: weight))
            #expect(result.hasNegativeCycle)
            #expect(reads == 2)
        }

        // The line is listed backwards, so each pass settles one more vertex.
        @Test func bellmanFordReadsEachCostOnceForAllPasses() {
            let graph = InlineGraph(edges: (0 ..< 9).reversed().map { ($0, $0 + 1) })
            var reads = 0
            var passes = 0
            let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, Int>.edge { _ in
                reads += 1
                return 1
            }
            let result = graph.shortestPaths(
                from: 0,
                using: .bellmanFord(weight: weight).observing { if case .relaxationIterationCompleted = $0 { passes += 1 } }
            )
            #expect(result.distance(to: 9) == .finite(9))
            #expect(result.path(to: 9, in: graph)?.vertices == Array(0 ... 9))
            #expect(passes == 9)
            #expect(reads == 9)
        }

        // The search starts at 3 and an edge leads to 4. The graph lists neither.
        private struct PartialListing: IncidenceGraph, VertexListGraph, EdgeListGraph {
            let arcs = [(3, 0), (0, 4), (4, 1), (0, 2), (2, 0)]
            func vertices() -> Range<Int> { 0 ..< 3 }
            var vertexCount: Int { 3 }
            func edges() -> Range<Int> { arcs.indices }
            var edgeCount: Int { arcs.count }
            func outgoingEdges(of vertex: Int) -> [Int] { arcs.indices.filter { arcs[$0].0 == vertex } }
            func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).count }
            func source(of edge: Int) -> Int? { arcs[edge].0 }
            func destination(of edge: Int) -> Int? { arcs[edge].1 }
        }

        @Test func searchesLabelTheirSourceAndTheListedVertices() {
            let graph = PartialListing()
            let bellmanFord = graph.shortestPaths(from: 3, using: .bellmanFord(weight: .uniform(2)))
            let spfa = graph.shortestPaths(from: 3, using: .spfa(weight: .uniform(2)))
            for row in [bellmanFord, spfa] {
                #expect(row.distances == [0: .finite(2), 1: .infinite, 2: .finite(4), 3: .finite(0)])
                #expect(row.predecessors == [0: 0, 2: 3])
                #expect(!row.hasNegativeCycle)
            }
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

        @Test func johnsonReusesEachOrientedRowForAllSources() {
            let graph = Roads()
            let costs = [7, -2, 5, 1]
            let result = graph.shortestPathsForAllPairs(using: .johnson(weight: .edge { costs[$0] }))
            #expect(result.distance(from: 2, to: 0) == .finite(-1))
            #expect(result.path(from: 2, to: 0, in: graph)?.edges == [3, 1])
            #expect(result.distance(from: 0, to: 2) == .finite(12))
            #expect(result.path(from: 0, to: 2, in: graph)?.edges == [0, 2])
            #expect(result.distance(from: 0, to: 3) == .infinite)
            #expect(graph.listing.consumedOnce)
            for row in graph.rows { #expect(row.consumedOnce) }
        }

        @Test(arguments: [-1, 0, 2])
        func johnsonReadsEachParallelEdgeOnceAndKeepsTheFirstTie(_ cost: Int) {
            let graph = CountedGraph(vertices: 4, arcs: [(2, 1), (2, 1), (1, 0), (1, 0), (2, 0)])
            let weight = graph.weight { $0 == 4 ? 8 : cost }
            let result = graph.shortestPathsForAllPairs(using: .johnson(weight: weight))
            #expect(result.distance(from: 2, to: 0) == .finite(cost * 2))
            #expect(result.path(from: 2, to: 0, in: graph)?.edges == [0, 2])
            #expect(graph.listings.count == 1 && graph.counts == 0)
            #expect(graph.rows == [0, 1, 2, 3])
            #expect(graph.costs == [2, 3, 0, 1, 4])
        }
    }
#endif
