import Benchmark
import Graphs

func registerSearchSnapshotBenchmarks() {
    let source = GridGraph.Vertex(x: 0, y: 0)
    let weight = CostDefinition<GridGraph, UInt>.uniform(1)
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)

    registerBreadthFirstForestBenchmarks(configuration: configuration)

    for count in [1_000, 4_000] {
        let corridor = GridGraph(width: count, height: 1, allowedDirections: [.right])
        let dijkstra = DijkstraVisits(on: corridor, from: source, edgeWeight: .nonnegative(weight))
        let aStar = AStarVisits(on: corridor, from: source, edgeWeight: .nonnegative(weight), heuristic: .uniform(UInt.zero), calculateTotalCost: +)
        let uniform = UniformCostSearchVisits(on: corridor, from: source, edgeWeight: .nonnegative(weight))
        let bfs = BreadthFirstSearchVisits(on: corridor, from: source)
        let dfs = DepthFirstSearchVisits(on: corridor, from: source)

        Benchmark("Snapshots/Dijkstra/previous-\(count)", configuration: configuration) { _ in keepPreviousVisit(dijkstra) }
        Benchmark("Snapshots/AStar/previous-\(count)", configuration: configuration) { _ in keepPreviousVisit(aStar) }
        Benchmark("Snapshots/UniformCost/previous-\(count)", configuration: configuration) { _ in keepPreviousVisit(uniform) }
        Benchmark("Snapshots/BFS/previous-\(count)", configuration: configuration) { _ in keepPreviousVisit(bfs) }
        Benchmark("Snapshots/DFS/previous-\(count)", configuration: configuration) { _ in keepPreviousVisit(dfs) }
        Benchmark("Snapshots/Dijkstra/stream-\(count)", configuration: configuration) { _ in
            for visit in dijkstra { blackHole(visit.currentDistance()) }
        }
    }

    for count in [4_000, 16_000] {
        var star = AdjacencyList()
        let center = star.addVertex()
        for _ in 1 ..< count {
            let leaf = star.addVertex()
            star.addEdge(from: center, to: leaf)
        }
        let graph = star
        Benchmark("Frontier/UnionFind/star-\(count)", configuration: configuration) { _ in
            blackHole(graph.isCyclic(using: .unionFind()))
        }
        Benchmark("Frontier/Bipartite/star-\(count)", configuration: configuration) { _ in
            blackHole(graph.isBipartite(using: .bfs()))
        }
        Benchmark("Frontier/BipartiteDFS/star-\(count)", configuration: configuration) { _ in
            blackHole(graph.isBipartite(using: .dfs()))
        }
        Benchmark("Frontier/Bipartition/star-\(count)", configuration: configuration) { _ in
            blackHole(graph.bipartition())
        }
        Benchmark("Frontier/DFSPreorder/star-\(count)", configuration: configuration) { _ in
            for vertex in graph.search(from: center, using: .dfs(order: .preorder)) { blackHole(vertex) }
        }
    }

    for count in [4_000, 16_000] {
        let corridor = GridGraph(width: count, height: 1, allowedDirections: [.right])
        let end = GridGraph.Vertex(x: count - 1, y: 0)
        Benchmark("Distance/BFS/corridor-\(count)", configuration: configuration) { _ in
            blackHole(corridor.unweightedDistance(from: source, to: end))
        }
        Benchmark("Reconstruction/BFSVertices/corridor-\(count)", configuration: configuration) { benchmark in
            let visit = BreadthFirstSearchVisits(on: corridor, from: source).first { $0.currentVertex == end }!
            benchmark.startMeasurement()
            blackHole(visit.vertices(to: end, in: corridor))
            benchmark.stopMeasurement()
        }
        Benchmark("Reconstruction/BFS/corridor-\(count)", configuration: configuration) { benchmark in
            let visit = BreadthFirstSearchVisits(on: corridor, from: source).first { $0.currentVertex == end }!
            benchmark.startMeasurement()
            blackHole(visit.path(to: end, in: corridor))
            benchmark.stopMeasurement()
        }
    }
}

/// Models a consumer comparing successive visits. Only two snapshots coexist.
private func keepPreviousVisit<S: Sequence>(_ visits: S) {
    var iterator = visits.makeIterator()
    var previous: S.Element?
    while let next = withExtendedLifetime(previous, { iterator.next() }) {
        blackHole(previous)
        previous = next
    }
    blackHole(previous)
}

private func registerBreadthFirstForestBenchmarks(configuration: Benchmark.Configuration) {
    for sharedTail in [false, true] {
        var input = AdjacencyList()
        let vertices = (0 ..< 4_096).map { _ in input.addVertex() }
        let roots = Array(vertices.prefix(2))
        if sharedTail {
            for root in roots {
                input.addEdge(from: root, to: vertices[2])
            }
            for index in 3 ..< vertices.count {
                input.addEdge(from: vertices[index - 1], to: vertices[index])
            }
        } else {
            // Alternating the two chains keeps BFS visit order identical in both fixtures.
            for index in 2 ..< vertices.count {
                input.addEdge(from: vertices[index - 2], to: vertices[index])
            }
        }

        let graph = input
        let shape = sharedTail ? "shared-tail" : "disjoint"
        let strategy = BreadthFirstSearch<AdjacencyList>()
        let endpoints = strategy.allowingTraversal { _, _ in true }
        let contextual = strategy.allowingTraversal { _ in true }

        Benchmark("BFSForest/\(shape)/endpoints", configuration: configuration) { benchmark in
            benchmark.startMeasurement()
            let order = graph.search(fromAnyOf: roots, using: endpoints).map(\.currentVertex)
            benchmark.stopMeasurement()
            precondition(order == vertices)
        }
        Benchmark("BFSForest/\(shape)/contextual", configuration: configuration) { benchmark in
            benchmark.startMeasurement()
            let order = graph.search(fromAnyOf: roots, using: contextual).map(\.currentVertex)
            benchmark.stopMeasurement()
            precondition(order == vertices)
        }
    }
}
