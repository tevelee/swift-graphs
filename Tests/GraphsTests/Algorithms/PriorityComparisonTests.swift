#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Testing

    @testable import Graphs

    struct PriorityComparisonTests {
        @Test func equalPrioritiesAgreeWithOrdering() {
            typealias Graph = AdjacencyList
            var graph = Graph()
            let a = graph.addVertex()
            let b = graph.addVertex()
            func check<Item: Comparable>(_ makeItem: (Graph.VertexDescriptor, UInt) -> Item) {
                let first = makeItem(a, 1)
                let tie = makeItem(b, 1)
                let revised = makeItem(a, 2)
                #expect(first == tie)
                #expect(!(first < tie))
                #expect(!(tie < first))
                #expect(first != revised)
                #expect(first < revised)
            }
            check { DijkstraVisits<Graph, UInt>.PriorityItem(vertex: $0, cost: .finite($1)) }
            check { AStarVisits<Graph, UInt, UInt, UInt>.PriorityItem(vertex: $0, totalCost: $1) }
            check { UniformCostSearchVisits<Graph, UInt>.PriorityItem(vertex: $0, cost: .finite($1)) }
            check { Yen<Graph, UInt>.PriorityItem(path: GraphPath(source: $0, destination: $0, vertices: [$0], edges: []), cost: .finite($1)) }
        }
    }
#endif
