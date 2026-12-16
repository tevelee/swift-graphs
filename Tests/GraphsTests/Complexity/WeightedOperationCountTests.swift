import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    struct WeightedOperationCountTests {
        // At size one the only edge is a self-loop. The current vertex
        // settles on extraction, before any of its incidences are examined.
        @Test(arguments: [1, 2, 8, 32])
        func uniformCostSkipsSettledDestinations(size: Int) {
            let graph = GraphFamily.dense.make(size: size).graph
            var checks = 0
            var examined = 0
            var outcomes = 0
            let strategy = DijkstraSearch(weight: graph.weight { _ in UInt(1) })
                .allowing { _, _ in
                    checks += 1
                    return true
                }
                .skippingSettledDestinations()
                .observing { event in
                    switch event {
                        case .edgeExamined: examined += 1
                        case .edgeRelaxed, .edgeNotRelaxed: outcomes += 1
                        default: break
                    }
                }
            let order = graph.search(from: 0, using: strategy).map(\.currentVertex)
            #expect(order.sorted() == Array(0 ..< size))
            #expect(examined == size * size)
            // Exactly one orientation of each distinct pair points forward.
            let forward = size * (size - 1) / 2
            #expect(checks == forward)
            #expect(graph.costs.count == forward)
            #expect(outcomes == forward)
        }
    }
#endif
