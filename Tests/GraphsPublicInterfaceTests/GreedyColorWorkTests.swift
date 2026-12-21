#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct GreedyColorWorkTests {
        @Test func checkingForLoopsDoesNotRereadNeighborColors() {
            typealias Input = SinglePassColoringTests.Input
            func check(_ algorithm: some ColoringAlgorithm<Input, Int>, neighbors: Int) {
                let graph = Input([(0, 1), (0, 1), (1, 2), (2, 0)])
                var accesses = 0
                var slots = IndexedPropertyMap<Int, Int?>(count: 4, repeating: 9) { vertex in
                    accesses += 1
                    return vertex
                }
                let summary = graph.colorGraph(storingIn: &slots, using: algorithm)
                #expect(summary.isProper && summary.colorCount == 3)
                // One clear and one assignment per vertex, plus one lookup per neighbor.
                #expect(accesses <= 2 * graph.vertexCount + neighbors)
            }
            check(.greedy(), neighbors: 6)
            check(.sequential(orderUsing: .sorted(by: <)), neighbors: 8)
        }

        private struct Port {
            let slot: Int
        }

        private struct Link: BidirectionalGraph, VertexListGraph {
            let target: Int
            func vertices() -> [Port] { [Port(slot: 0), Port(slot: 1)] }
            func outgoingEdges(of vertex: Port) -> [Int] { vertex.slot == 0 ? [0] : [] }
            func incomingEdges(of vertex: Port) -> [Int] { vertex.slot == target ? [0] : [] }
            func source(of edge: Int) -> Port? { Port(slot: 0) }
            func destination(of edge: Int) -> Port? { Port(slot: target) }
        }

        @Test(arguments: [0, 1])
        func detectsLoopsWithoutDescriptorEquality(target: Int) {
            var slots = IndexedPropertyMap(count: 2, repeating: Int?.none, index: \Port.slot)
            let summary = Link(target: target).colorGraph(storingIn: &slots)
            #expect(summary.isProper == (target == 1))
            #expect(summary.colorCount == target + 1)
        }
    }
#endif
