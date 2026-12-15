#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing
    private struct Fare: Comparable {
        let minutes: UInt
        let price: Double
        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.minutes == rhs.minutes ? lhs.price < rhs.price : lhs.minutes < rhs.minutes
        }
    }
    @Test func customDominanceKeepsMixedUnitsAndPrunesEqualCosts() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 1, 0)
            (1, 2, 1)
            (0, 2, 4)
            (0, 2, 6)
        }
        func extend(_ cost: Fare, _ edge: WeightedGraph<Int, UInt>.EdgeDescriptor) -> Fare {
            let minutes = graph[edge]
            return Fare(minutes: cost.minutes + minutes, price: cost.price + (minutes == 0 ? 0 : 1.25))
        }
        let start = Fare(minutes: 0, price: 0)
        let routes = graph.paretoPaths(
            from: 0,
            to: 2,
            using: .multiObjectiveDijkstra(initial: start, extending: extend, dominates: { $0.minutes <= $1.minutes && $0.price <= $1.price })
        )
        #expect(routes.map(\.costs) == [Fare(minutes: 2, price: 2.5), Fare(minutes: 4, price: 1.25)])
        let fastest = graph.paretoPaths(from: 0, to: 2, using: .multiObjectiveDijkstra(initial: start, extending: extend, dominates: { $0 < $1 }))
        #expect(fastest.map(\.path.vertices) == [[0, 1, 2]])
    }

    // Vector strategies infer Costs from their method's return type.
    private struct ClientTradeOffs: ParetoRouteAlgorithm {
        typealias Graph = WeightedGraph<Int, UInt>
        typealias Event = RouteSearchEvent<Int>
        func paretoPaths(from source: Int, to destination: Int, in graph: Graph) -> AlgorithmResults<ParetoPath<Int, Graph.EdgeDescriptor, UInt>, Event> {
            graph.paretoPaths(from: source, to: destination, using: .multiObjectiveDijkstra(minimizing: .value, .unit))
        }
    }
    @Test func clientTradeOffsInferVectorCostsThroughObservers() {
        let graph = WeightedGraph<Int, UInt> { (0, 1, 2) }
        func costs(using strategy: some ParetoRouteAlgorithm<WeightedGraph<Int, UInt>, [UInt]>) -> [[UInt]] {
            graph.paretoPaths(from: 0, to: 1, using: strategy).map(\.costs)
        }
        let expected: [[UInt]] = [[2, 1]]
        #expect(costs(using: ClientTradeOffs().observing(.vertexExamined) { _ in }) == expected)
        #expect(costs(using: .multiObjectiveDijkstra(minimizing: .value, .unit)) == expected)
    }
#endif
