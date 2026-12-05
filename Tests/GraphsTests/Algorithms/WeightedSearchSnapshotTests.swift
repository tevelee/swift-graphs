#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct WeightedSearchSnapshotTests {
        @Test func retainedVisitsKeepTheDistanceAndPredecessorAtRelaxation() throws {
            var graph = AdjacencyList()
            let start = graph.addVertex()
            let via = graph.addVertex()
            let end = graph.addVertex()
            let direct = try #require(graph.addEdge(from: start, to: end) { $0.weight = 9 })
            graph.addEdge(from: start, to: via) { $0.weight = 1 }
            let shortcut = try #require(graph.addEdge(from: via, to: end) { $0.weight = 2 })
            let weight: CostDefinition<AdjacencyList, Double> = .property(\.weight)

            func check<S: Sequence>(_ visits: S) throws
            where S.Element: ShortestPathResult<AdjacencyList.VertexDescriptor, AdjacencyList.EdgeDescriptor, Double> {
                var iterator = visits.makeIterator()
                let first = try #require(iterator.next())
                let second = try #require(iterator.next())
                #expect(first.distance(of: end) == .finite(9))
                #expect(first.predecessorEdge(of: end) == direct)
                #expect(second.distance(of: end) == .finite(3))
                #expect(second.predecessorEdge(of: end) == shortcut)
            }

            try check(Dijkstra(on: graph, from: start, edgeWeight: weight))
            try check(UniformCostSearch(on: graph, from: start, edgeWeight: weight))
            try check(AStar(on: graph, from: start, edgeWeight: weight, heuristic: .uniform(0.0), calculateTotalCost: +))
        }
    }
#endif
