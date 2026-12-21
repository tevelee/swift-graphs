#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    @Test func bidirectionalAndBottleneckObjectives() {
        let graph = WeightedGraph<Int, Int> {
            (0, 3, 4)
            (0, 1, 7)
            (1, 3, 6)
            (0, 2, 2)
            (2, 3, 3)
        }
        #expect(graph.shortestPath(from: 0, to: 3, using: .bidirectionalBFS())?.vertices == [0, 3])
        #expect(graph.shortestPath(from: 0, to: 3, using: .widest(weight: .value))?.vertices == [0, 1, 3])
        #expect(graph.shortestPath(from: 0, to: 3, using: .minimax(weight: .value))?.vertices == [0, 2, 3])
        #expect(graph.shortestPath(from: 3, to: 0, using: .widest(weight: .value)) == nil)
        #expect(graph.shortestPath(from: 3, to: 3, using: .minimax(weight: .value))?.edges.isEmpty == true)
    }

    @Test func directedRoutesAgreeWithSimplePathEnumeration() {
        let pairs = (0 ..< 4).flatMap { a in (0 ..< 4).filter { $0 != a }.map { (a, $0) } }
        for mask in 0 ..< 4096 {
            let edges = pairs.enumerated().compactMap { i, p in mask & (1 << i) == 0 ? nil : (p.0, p.1, (i * 7) % 11 - 5) }
            let graph = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3]) { for edge in edges { edge } }
            var lengths: [Int] = []
            var sums: [Int] = []
            var widths: [Int] = []
            var peaks: [Int] = []
            func visit(_ vertex: Int, _ seen: Set<Int>, _ weights: [Int]) {
                if vertex == 3 {
                    lengths.append(weights.count)
                    sums.append(weights.map(abs).reduce(0, +))
                    widths.append(weights.min()!)
                    peaks.append(weights.max()!)
                    return
                }
                for (u, v, w) in edges where u == vertex && !seen.contains(v) {
                    visit(v, seen.union([v]), weights + [w])
                }
            }
            visit(0, [0], [])
            let path = graph.shortestPath(from: 0, to: 3, using: .bidirectionalBFS())
            let cheapest = graph.shortestPath(
                from: 0,
                to: 3,
                using: .bidirectionalDijkstra(weight: .init { edge, input in UInt(abs(input[edge])) })
            )
            let wide = graph.shortestPath(from: 0, to: 3, using: .widest(weight: .value))
            let low = graph.shortestPath(from: 0, to: 3, using: .minimax(weight: .value))
            #expect(path?.edges.count == lengths.min(), "mask \(mask)")
            let cost: Int? = cheapest?.edges.reduce(0) { $0 + abs(graph[$1]) }
            #expect(cost == sums.min(), "mask \(mask)")
            for route in [path, cheapest].compactMap({ $0 }) {
                #expect(route.vertices == [0] + route.edges.compactMap(graph.destination), "mask \(mask)")
                #expect(route.vertices == route.edges.compactMap(graph.source) + [3], "mask \(mask)")
            }
            #expect(wide?.edges.map { graph[$0] }.min() == widths.max(), "mask \(mask)")
            #expect(low?.edges.map { graph[$0] }.max() == peaks.min(), "mask \(mask)")
        }
    }
#endif
