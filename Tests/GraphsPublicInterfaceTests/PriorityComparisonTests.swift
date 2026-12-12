#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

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
            check { Dijkstra<Graph, UInt>.PriorityItem(vertex: $0, cost: .finite($1)) }
            check { AStar<Graph, UInt, UInt, UInt>.PriorityItem(vertex: $0, totalCost: $1) }
            check { UniformCostSearch<Graph, UInt>.PriorityItem(vertex: $0, cost: .finite($1)) }
            check { BacktrackingDijkstra<Graph, UInt>.PriorityItem(vertex: $0, cost: .finite($1)) }
            check { BidirectionalDijkstra<Graph, UInt>.PriorityItem(vertex: $0, cost: .finite($1), direction: $0 == a ? .forward : .backward) }
            check { Yen<Graph, UInt>.PriorityItem(path: Path(source: $0, destination: $0, vertices: [$0], edges: []), cost: .finite($1)) }
        }
    }
#endif
