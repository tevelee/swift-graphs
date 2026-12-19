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

        @Test func staleOffersDoNotSpendAnotherExpansionOrReopenTheRow() {
            let arcs = [(0, 1), (0, 1), (0, 2), (2, 1), (1, 3)]
            let costs: [UInt] = [9, 7, 1, 2, 10]
            let graph = CountedGraph(vertices: 4, arcs: arcs)
            let search = DijkstraSearch(weight: graph.weight { costs[$0] })
                .skippingSettledDestinations()
                .stoppingAfterExpanding(4)
            let visits = Array(graph.search(from: 0, using: search))
            // Both stale offers to 1 cost less than the best route to 3.
            #expect(visits.map(\.currentVertex) == [0, 2, 1, 3])
            #expect(visits.last?.distance(to: 3) == .finite(13))
            #expect(graph.rows == [0, 2, 1, 3])
            #expect(graph.costs == [0, 1, 2, 3, 4])
        }

        // A single goal query has no use for tentative labels beyond the goal.
        // This is a work budget for unobserved queries. A search iterator still
        // expands the vertex so that it can resume and publish a complete visit.
        @Test(arguments: [1, 2, 64])
        func unobservedGoalSkipsItsRow(size: Int) {
            let graph = GraphFamily.star.make(size: size).graph
            let dijkstra = DijkstraSearch(weight: graph.weight { _ in UInt(1) })
            #expect(graph.shortestDistance(from: 0, to: 0, using: dijkstra) == 0)
            #expect(graph.shortestPath(from: 0, to: 0, using: dijkstra.skippingSettledDestinations())?.edges.isEmpty == true)
            #expect(graph.rows.isEmpty && graph.costs.isEmpty)

            let incoming = CountedGraph(vertices: size + 2, arcs: [(0, 1)] + (2 ... (size + 1)).map { (1, $0) })
            let search = DijkstraSearch(weight: incoming.weight { _ in UInt(1) })
            #expect(incoming.shortestPath(from: 0, to: 1, using: search)?.edges == [0])
            #expect(incoming.shortestDistance(from: 0, to: 1, using: search.skippingSettledDestinations()) == 1)
            #expect(incoming.rows == [0, 0])
            #expect(incoming.costs == [0, 0])
        }

        @Test func observedGoalFinishesItsRowAndHonorsBudget() {
            let graph = GraphFamily.chain.make(size: 2).graph
            let search = DijkstraSearch(weight: graph.weight { _ in UInt(1) })
            #expect(graph.shortestDistance(from: 0, to: 0, using: search.stoppingAfterExpanding(0)) == nil)
            #expect(graph.rows.isEmpty)
            var finished: [Int] = []
            let observed = search.stoppingAfterExpanding(2).observing { event in
                if case .vertexFinished(let vertex) = event { finished.append(vertex) }
            }
            #expect(graph.shortestDistance(from: 0, to: 1, using: observed) == 1)
            #expect(finished == [0, 1])
            #expect(graph.costs == [0, 1])
        }
    }
#endif
