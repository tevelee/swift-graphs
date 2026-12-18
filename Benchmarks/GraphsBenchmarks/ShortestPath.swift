import Benchmark
import Graphs

func registerShortestPathBenchmarks() {
    // MARK: Dijkstra

    Benchmark("ShortestPath/Dijkstra/sparse-1k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 1_000, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var last: Dijkstra<BenchGraph, Nonnegative<Double>>.Result?
            for r in Dijkstra(on: graph, from: source, edgeWeight: .nonnegative(.property(\.weight))) {
                last = r
            }
            blackHole(last)
        }
    }

    Benchmark("ShortestPath/Dijkstra/sparse-10k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 10_000, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var last: Dijkstra<BenchGraph, Nonnegative<Double>>.Result?
            for r in Dijkstra(on: graph, from: source, edgeWeight: .nonnegative(.property(\.weight))) {
                last = r
            }
            blackHole(last)
        }
    }

    Benchmark("ShortestPath/Dijkstra/dense-500-d50") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 500, avgDegree: 50)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var last: Dijkstra<BenchGraph, Nonnegative<Double>>.Result?
            for r in Dijkstra(on: graph, from: source, edgeWeight: .nonnegative(.property(\.weight))) {
                last = r
            }
            blackHole(last)
        }
    }

    // MARK: Eager Dijkstra distance maps

    let roads = TwoStepRoads(last: 1_500)
    for pattern in ShortcutCosts.allCases {
        Benchmark("ShortestPath/Dijkstra/map-\(pattern.rawValue)-1500") { benchmark in
            let weight: CostDefinition<TwoStepRoads, UInt>
            switch pattern {
                case .equal: weight = .uniform(1)
                case .once: weight = .edge { $0 == 1 ? 3 : 1 }
                case .repeated: weight = .edge { $0.isMultiple(of: 2) ? 1 : 3 }
            }

            benchmark.startMeasurement()
            let distances = roads.shortestDistances(from: 0, using: .dijkstra(weight: weight))
            benchmark.stopMeasurement()
            precondition(distances.count == roads.last + 1)
            for vertex in 0 ... roads.last {
                precondition(distances[vertex] == pattern.distance(to: vertex))
            }
        }
    }

    for destinations in [1, 16, 16_384] {
        let fan = OutgoingRoads(destinations: destinations)
        for budget in [1, destinations + 1] {
            Benchmark("ShortestPath/Dijkstra/heap-targets-\(destinations)-budget-\(budget)") { benchmark in
                let weight = CostDefinition<OutgoingRoads, UInt>.edge { UInt(fan.size - $0) }
                benchmark.startMeasurement()
                let result = fan.shortestDistances(
                    from: 0, using: .dijkstra(weight: weight).stoppingAfterExpanding(budget)
                )
                benchmark.stopMeasurement()
                precondition(result.count == budget && result[0] == 0)
                for target in 1 ..< budget {
                    precondition(result[target] == UInt(1 + destinations - target))
                }
            }
        }
    }

    // MARK: Single-pair Dijkstra (via the high-level facade)

    Benchmark("ShortestPath/Dijkstra/single-pair-10k") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 10_000, avgDegree: 8)
        let source = vertices[0]
        let target = vertices[vertices.count - 1]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let path = graph.shortestPath(from: source, to: target, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
            blackHole(path)
        }
    }

    // MARK: IDA*

    // A zero heuristic gives one contour for zero-cost edges and one per
    // distance threshold for unit costs. Both chains have a unique route.
    for (length, cost) in [(128, UInt(0)), (32, UInt(1))] {
        let contours = cost == 0 ? 1 : length + 1
        let name = "ShortestPath/IDAStar/chain-\(length)-contours-\(contours)"
        let graph = InlineGraph(edges: (0 ..< length).map { ($0, $0 + 1) })

        Benchmark("\(name)/plain") { benchmark in
            let path = graph.shortestPath(from: 0, to: length, using: .idaStar(weight: .uniform(cost), heuristic: .uniform(0)))
            benchmark.stopMeasurement()
            precondition(path?.vertices == Array(0 ... length) && path?.edges.count == length)
        }

        Benchmark("\(name)/cancellable") { benchmark in
            let path = try? graph.withTaskCancellation { view in
                view.shortestPath(from: 0, to: length, using: .idaStar(weight: .uniform(cost), heuristic: .uniform(0)))
            }
            benchmark.stopMeasurement()
            precondition(path?.vertices == Array(0 ... length) && path?.edges.count == length)
        }
    }

    // MARK: Bidirectional Dijkstra

    Benchmark("ShortestPath/BidirectionalDijkstra/sparse-10k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 10_000, avgDegree: 8)
        let source = vertices[0]
        let target = vertices[vertices.count - 1]
        let weight: CostDefinition<BenchGraph, Double> = .property(\.weight)
        let algorithm: BidirectionalDijkstraShortestPath<BenchGraph, Nonnegative<Double>> = .bidirectionalDijkstra(weight: .nonnegative(weight))
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let path = graph.shortestPath(from: source, to: target, using: algorithm)
            blackHole(path)
        }
    }

    // MARK: Bellman-Ford (O(V·E) — keep small)

    Benchmark("ShortestPath/BellmanFord/sparse-500-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 500, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.shortestPaths(
                from: source,
                using: .bellmanFord(weight: .property(\.weight))
            )
            blackHole(result)
        }
    }

    Benchmark("ShortestPath/BellmanFord/single-pair-500") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 500, avgDegree: 8)
        let search = BellmanFord(on: graph, edgeWeight: .property(\.weight))
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(search.shortestPath(from: vertices[0], to: vertices[499]))
        }
    }

    // MARK: SPFA

    Benchmark("ShortestPath/SPFA/sparse-1k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 1_000, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.shortestPaths(from: source, using: .spfa(weight: .property(\.weight)))
            blackHole(result)
        }
    }
}

// From each vertex, the even edge moves one step and the odd edge moves two.
private struct TwoStepRoads: IncidenceGraph, Sendable {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int
    let last: Int

    func source(of edge: Int) -> Int? { edge / 2 }
    func destination(of edge: Int) -> Int? { edge / 2 + 1 + edge % 2 }
    func outgoingEdges(of vertex: Int) -> Range<Int> {
        let start = 2 * vertex
        return start ..< (start + min(2, last - vertex))
    }
}

private enum ShortcutCosts: String, CaseIterable {
    case equal, once, repeated

    func distance(to vertex: Int) -> UInt {
        switch self {
            case .equal: return UInt((vertex + 1) / 2)
            case .once: return vertex == 0 ? 0 : UInt(1 + vertex / 2)
            case .repeated: return UInt(vertex)
        }
    }
}

private struct OutgoingRoads: IncidenceGraph, Sendable {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int
    let size = 16_384
    let destinations: Int

    func source(of edge: Int) -> Int? { 0 }
    func destination(of edge: Int) -> Int? { 1 + edge % destinations }
    func outgoingEdges(of vertex: Int) -> Range<Int> { 0 ..< (vertex == 0 ? size : 0) }
}
