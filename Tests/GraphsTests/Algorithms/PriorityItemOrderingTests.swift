#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Testing

    @testable import Graphs

    struct PriorityItemOrderingTests {
        @Test func equalCostsTieWhateverTheVertexOrDirection() {
            typealias Backtracking = BacktrackingDijkstraRun<AdjacencyList, UInt>
            typealias TwoWay = BidirectionalDijkstraRun<AdjacencyList, UInt>
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            func check<Item: Comparable>(_ first: Item, _ tie: Item, _ revised: Item) {
                #expect(first == tie)
                #expect(!(first < tie))
                #expect(!(tie < first))
                #expect(first != revised)
                #expect(first < revised)
            }
            check(
                Backtracking.PriorityItem(vertex: a, cost: .finite(1)),
                Backtracking.PriorityItem(vertex: b, cost: .finite(1)),
                Backtracking.PriorityItem(vertex: a, cost: .finite(2))
            )
            check(
                TwoWay.PriorityItem(vertex: a, cost: .finite(1), direction: .forward),
                TwoWay.PriorityItem(vertex: b, cost: .finite(1), direction: .backward),
                TwoWay.PriorityItem(vertex: a, cost: .finite(2), direction: .forward)
            )
        }
    }
#endif
