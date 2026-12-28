#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ProductEdgeSharingTests {
        @Test func countFloorChangesInAnotherTask() async {
            let floors = InlineGraph(edges: [(0, 1)])
            let rooms = InlineGraph(edges: [("A", "B")])

            func check<S: Sequence & Sendable>(_ edges: S, total: Int, changes: Int) async where S.Element == SimpleEdge<Pair<Int, String>> {
                let worker = Task.detached {
                    edges.reduce(0) { count, edge in
                        count + (edge.source.first != edge.destination.first ? 1 : 0)
                    }
                }
                #expect(edges.reduce(0) { count, _ in count + 1 } == total)
                let result = await worker.value
                #expect(result == changes)
            }

            await check(CartesianProductGraph(left: floors, right: rooms).edges(), total: 4, changes: 2)
            await check(TensorProductGraph(left: floors, right: rooms).edges(), total: 1, changes: 1)
            await check(StrongProductGraph(left: floors, right: rooms).edges(), total: 5, changes: 3)
            await check(LexicographicProductGraph(left: floors, right: rooms).edges(), total: 6, changes: 4)
        }
    }
#endif
