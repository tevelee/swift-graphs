import Benchmark
import OrderedCollections
import Graphs

func registerTraversalBenchmarks() {
    let room = GridGraph(width: 256, height: 256)
    let start = GridGraph.Vertex(x: 0, y: 0)
    let endCell = GridGraph.Vertex(x: 255, y: 255)
    Benchmark("Traversal/BFS/fresh-map/point") { _ in
        var hops = room.vertexMap(repeating: Int?.none)
        blackHole(room.unweightedDistance(from: start, to: endCell, storingIn: &hops))
    }
    Benchmark("Traversal/BFS/fresh-map/all") { _ in
        var hops = room.vertexMap(repeating: Int?.none)
        room.unweightedDistances(from: start, storingIn: &hops)
        blackHole(hops)
    }

    // MARK: BFS

    let counting = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 2, maxDuration: .seconds(1), maxIterations: 20)
    let end = 4_000
    Benchmark("Traversal/ShortestPathCount/chain-4000", configuration: counting) { benchmark in
        let graph = InlineGraph(vertices: Array(0...end)) { vertex in vertex < end ? [vertex + 1] : [] }
        precondition(graph.shortestPathCount(from: 0, to: end) == 1)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations { blackHole(graph.shortestPathCount(from: 0, to: end)) }
        benchmark.stopMeasurement()
    }
    Benchmark("Traversal/ShortestPathCount/wide-4000", configuration: counting) { benchmark in
        let graph = InlineGraph(vertices: Array(0...end)) { vertex -> [Int] in
            if vertex == 0 { return Array(1..<end) }
            return vertex < end ? [end, end] : []
        }
        precondition(graph.shortestPathCount(from: 0, to: end) == 2 * (end - 1))
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations { blackHole(graph.shortestPathCount(from: 0, to: end)) }
        benchmark.stopMeasurement()
    }

    for length in [1_000, 8_000] {
        Benchmark("Traversal/BFS/corridor-\(length)/depth") { benchmark in
            var graph = AdjacencyList()
            let source = graph.addVertex()
            var previous = source
            for _ in 1..<length {
                let next = graph.addVertex()
                graph.addEdge(from: previous, to: next)
                previous = next
            }

            benchmark.startMeasurement()
            for _ in benchmark.scaledIterations {
                for visit in graph.search(from: source, using: .bfs()) {
                    blackHole(visit.depth())
                }
            }
        }
    }

    Benchmark("Traversal/BFS/sparse-10k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 10_000, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var count = 0
            for _ in BreadthFirstSearchVisits(on: graph, from: source) {
                count += 1
            }
            blackHole(count)
        }
    }

    Benchmark("Traversal/BFS/sparse-50k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 50_000, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var count = 0
            for _ in BreadthFirstSearchVisits(on: graph, from: source) {
                count += 1
            }
            blackHole(count)
        }
    }

    let grid = GridGraph(width: 128, height: 32)
    let origin = GridGraph.Vertex(x: 0, y: 0)
    // Only the first row can cross the middle column from the left.
    let canCross: @Sendable (GridGraph.Vertex, GridGraph.Vertex) -> Bool = { from, to in
        from.x != 63 || to.x != 64 || from.y == 0
    }
    let endpointPolicy = BreadthFirstSearch<GridGraph>().allowingTraversal(canCross)
    let contextualPolicy = BreadthFirstSearch<GridGraph>().allowingTraversal { canCross($0.from, $0.to) }
    func registerGridDistances(_ name: String, using policy: some ShortestDistancesAlgorithm<GridGraph, Int>) {
        Benchmark("Traversal/BFS/grid-distances/\(name)") { benchmark in
            for _ in benchmark.scaledIterations {
                var hops = grid.vertexMap(repeating: Int?.none)
                grid.shortestDistances(from: origin, storingIn: &hops, using: policy)
                blackHole(hops)
            }
        }
    }
    registerGridDistances("endpoints", using: endpointPolicy)
    registerGridDistances("context", using: contextualPolicy)

    Benchmark("Traversal/Grid/successors") { _ in
        var checksum = 0
        for vertex in grid.vertices() {
            for next in grid.successors(of: vertex) { checksum += next.x }
        }
        blackHole(checksum)
    }
    Benchmark("Traversal/Grid/predecessors") { _ in
        var checksum = 0
        for vertex in grid.vertices() {
            for previous in grid.predecessors(of: vertex) { checksum += previous.x }
        }
        blackHole(checksum)
    }

    // MARK: DFS

    Benchmark("Traversal/DFS/sparse-10k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 10_000, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var count = 0
            for _ in DepthFirstSearchVisits(on: graph, from: source) {
                count += 1
            }
            blackHole(count)
        }
    }

    Benchmark("Traversal/DFS/sparse-50k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 50_000, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var count = 0
            for _ in DepthFirstSearchVisits(on: graph, from: source) {
                count += 1
            }
            blackHole(count)
        }
    }

    registerDiscoveryBenchmarks()
}

private func registerDiscoveryBenchmarks() {
    Benchmark("Traversal/BFS/with-visitor-10k") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 10_000, avgDegree: 8)
        let source = vertices[0]
        var observed = 0
        let traversal = BreadthFirstSearchVisits(on: graph, from: source)
            .observing(BreadthFirstSearch<BenchGraph>.EventCases.vertexDiscovered) { _ in
                observed += 1
            }
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var count = 0
            for _ in traversal {
                count += 1
            }
            blackHole(count)
        }
        blackHole(observed)
    }
}
