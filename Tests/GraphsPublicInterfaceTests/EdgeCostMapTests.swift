#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct EdgeCostMapTests {
        private struct Fares: PropertyMap {
            subscript(edge: SimpleEdge<Int>) -> Int {
                edge.source == 0 && edge.destination == 2 ? 10 : 1
            }
        }

        private struct Shipment: EdgeProtocol {
            let source: Int
            let destination: Int
            let minutes: Int
        }

        @Test func edgeValuesSupplyWeightsByKeyPathOrClosure() {
            let routes = InlineGraph(edges: [
                Shipment(source: 0, destination: 2, minutes: 8),
                Shipment(source: 0, destination: 1, minutes: 2),
                Shipment(source: 1, destination: 2, minutes: 3),
            ])
            let elapsed = routes.shortestDistances(from: 0, using: .dijkstra(weight: .nonnegative(.edge(\.minutes))))
            let legs = routes.shortestDistances(from: 0, using: .dijkstra(weight: .nonnegative(.edge { _ in 1 })))
            #expect(elapsed[2] == 5)
            #expect(legs[2] == 1)
        }

        @Test func dictionaryCostsUseAnExplicitFallback() {
            let direct = SimpleEdge(source: 0, destination: 2)
            let tariffs = [direct: 9]
            let routes = InlineGraph(edges: [(0, 2), (0, 1), (1, 2)])
            let fares = routes.shortestDistances(from: 0, using: .dijkstra(weight: .nonnegative(.map(tariffs, default: 1))))
            #expect(fares[2] == 2)
            let metered = routes.shortestDistances(from: 0, using: .dijkstra(weight: .nonnegative(.map(tariffs, default: 10))))
            #expect(metered[2] == 9)
        }

        @Test func dijkstraReadsCostsFromAnExternalMap() {
            let routes = InlineGraph(edges: [(0, 2), (0, 1), (1, 2)])
            let path = routes.shortestPath(from: 0, to: 2, using: .dijkstra(weight: .nonnegative(.map(Fares()))))
            #expect(path?.vertices == [0, 1, 2])
        }
    }
#endif
