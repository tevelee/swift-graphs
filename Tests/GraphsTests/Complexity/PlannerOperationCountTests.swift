import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    struct PlannerOperationCountTests {
        @Test(arguments: [1, 2, 8, 128], [false, true])
        func parallelEdgesShareOneUpdatePerNeighbor(width: Int, forward: Bool) throws {
            // Alternate neighbors so comparing only consecutive incidences is insufficient.
            let graph = WeightedGraph<Int, UInt> {
                for cost in (1 ... width).reversed() {
                    for neighbor in 1 ... 3 {
                        if forward {
                            (0, neighbor, UInt(cost))
                        } else {
                            (neighbor, 0, UInt(cost))
                        }
                    }
                }
            }
            var prices = 0
            let weight = CostDefinition<WeightedGraph<Int, UInt>, UInt> { edge, graph in
                prices += 1
                return graph[edge]
            }
            let distance: () -> UInt?
            let close: () -> Void
            let restore: () -> Void
            if forward {
                let plan = graph.planner(from: 0, to: 1, using: .lpaStar(weight: weight))
                let cheapest = try #require(graph.incomingEdges(of: 1).first { graph[$0] == 1 })
                distance = plan.distance
                close = { plan.setCost(nil, for: cheapest) }
                restore = { plan.restoreCost(for: cheapest) }
            } else {
                let plan = graph.planner(from: 1, to: 0, using: .dStarLite(weight: weight))
                let cheapest = try #require(graph.outgoingEdges(of: 1).first { graph[$0] == 1 })
                distance = plan.distance
                close = { plan.setCost(nil, for: cheapest) }
                restore = { plan.restoreCost(for: cheapest) }
            }

            #expect(distance() == 1)
            #expect(prices <= 3 * width)
            prices = 0
            close()
            #expect(distance() == (width == 1 ? nil : 2))
            // A cost increase can invalidate and then replace the old label.
            #expect(prices <= 2 * (width - 1))
            prices = 0
            restore()
            #expect(distance() == 1)
            #expect(prices <= width)
        }
    }
#endif
