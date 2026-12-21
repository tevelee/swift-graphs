import Benchmark
import Graphs

func registerRoutingBenchmarks() {
    let config = Benchmark.Configuration(maxDuration: .seconds(1), maxIterations: 20)
    let grid = GridGraph(width: 32, height: 32)
    let start = GridGraph.Vertex(x: 0, y: 0)
    let goal = GridGraph.Vertex(x: 31, y: 31)

    for density in [0, 25] {
        Benchmark("Routing/JumpPoint/32x32-interior-\(density)pct", configuration: config) { benchmark, walls in
            let path = grid.shortestPath(from: start, to: goal, using: .jumpPointSearch(blocked: walls))
            benchmark.stopMeasurement()
            precondition(path?.edges.count == 62 && path?.vertices.contains(where: walls.contains) == false)
        } setup: { () -> Set<GridGraph.Vertex> in
            // Keep a shortest path along the top and right boundaries.
            var rng = SplitMix64(seed: 42)
            return Set(grid.vertices().filter { $0.y > 0 && $0.x < 31 && rng.next(upperBound: 100) < density })
        }
    }

    Benchmark("Routing/ALT/build-2-landmarks", configuration: config) { benchmark in
        let index = grid.landmarks(count: 2, weight: .unit)
        benchmark.stopMeasurement()
        precondition(index.landmarks.count == 2)
        blackHole(index)
    }
    Benchmark("Routing/ALT/8-queries", configuration: config) { benchmark in
        let index = grid.landmarks(count: 2, weight: .unit)
        let goals = (24 ... 31).map { GridGraph.Vertex(x: $0, y: 31) }
        benchmark.startMeasurement()
        var total = 0
        for destination in goals {
            total += Int(grid.shortestDistance(from: start, to: destination, using: .aStar(weight: .unit, heuristic: index.heuristic(to: destination)))!)
        }
        benchmark.stopMeasurement()
        precondition(total == goals.reduce(0) { $0 + $1.x + $1.y })
    }

    registerHierarchyBenchmarks(config)
    registerRepairBenchmarks(config)
    registerParetoBenchmarks(config)
}

private func registerHierarchyBenchmarks(_ config: Benchmark.Configuration) {
    let n = 256
    func cycle() -> WeightedGraph<Int, UInt> {
        WeightedGraph { for v in 0 ..< n { (v, (v + 1) % n, 1) } }
    }

    Benchmark("Routing/ContractionHierarchy/prepare-cycle-256", configuration: config) { benchmark, graph in
        let index = graph.contractionHierarchy(weight: .value)
        benchmark.stopMeasurement()
        precondition(index.shortestDistance(from: 0, to: n - 1) == UInt(n - 1))
    } setup: {
        cycle()
    }
    Benchmark("Routing/ContractionHierarchy/prepare-grid-12x12", configuration: config) { benchmark, grid in
        let index = grid.contractionHierarchy(weight: .unit)
        benchmark.stopMeasurement()
        precondition(index.shortestDistance(from: .init(x: 0, y: 0), to: .init(x: 11, y: 11)) == 22)
    } setup: {
        GridGraph(width: 12, height: 12)
    }
    Benchmark("Routing/ContractionHierarchy/restore-cycle-256", configuration: config) { benchmark, fixture in
        let (graph, snapshot) = fixture
        let index = ContractionHierarchy.restore(from: snapshot, graph: graph, weight: .value)
        benchmark.stopMeasurement()
        precondition(index.shortestDistance(from: 0, to: n - 1) == UInt(n - 1))
    } setup: { () -> (WeightedGraph<Int, UInt>, ContractionHierarchySnapshot<Int, UInt>) in
        let graph = cycle()
        return (graph, graph.contractionHierarchy(weight: .value).snapshot())
    }
    Benchmark("Routing/ContractionHierarchy/16-paths-cycle-256", configuration: config) { benchmark, index in
        let paths = (0 ..< 16).map { index.shortestPath(from: $0, to: $0 + n / 2) }
        benchmark.stopMeasurement()
        for (start, path) in paths.enumerated() {
            precondition(path?.vertices == Array(start ... (start + n / 2)))
        }
    } setup: {
        cycle().contractionHierarchy(weight: .value)
    }

    Benchmark("Routing/ContractionHierarchy/16-distances-cycle-256", configuration: config) { benchmark, index in
        let distances = (0 ..< 16).map { index.shortestDistance(from: $0, to: $0 + n / 2) }
        benchmark.stopMeasurement()
        precondition(distances.allSatisfy { $0 == UInt(n / 2) })
    } setup: {
        cycle().contractionHierarchy(weight: .value)
    }

    // Reaching vertex 2 settles the optimum before its outgoing row is needed.
    func hub() -> ContractionHierarchy<WeightedGraph<Int, UInt>, UInt> {
        let graph = WeightedGraph<Int, UInt> {
            for v in 0 ..< 2 { (v, v + 1, 1) }
            for v in 3 ..< n + 3 { (2, v, 1) }
        }
        return graph.contractionHierarchy(weight: .value, vertexRank: { $0 })
    }
    Benchmark("Routing/ContractionHierarchy/distance-hub-256", configuration: config) { benchmark, index in
        let distance = index.shortestDistance(from: 0, to: 2)
        benchmark.stopMeasurement()
        precondition(distance == 2)
    } setup: {
        hub()
    }
    Benchmark("Routing/ContractionHierarchy/path-hub-256", configuration: config) { benchmark, index in
        let path = index.shortestPath(from: 0, to: 2)
        benchmark.stopMeasurement()
        precondition(path?.vertices == [0, 1, 2])
    } setup: {
        hub()
    }

    // The final arc makes regrouping unsafe for this component. The queries
    // stay on the unit-cost prefix so their expected distances remain exact.
    func chain() -> ContractionHierarchy<WeightedGraph<Int, Double>, Nonnegative<Double>> {
        let graph = WeightedGraph<Int, Double> {
            for v in 0 ..< n { (v, v + 1, 1.0) }
            (n, n + 1, Double(1 << 53))
        }
        return graph.contractionHierarchy(weight: .nonnegative(.value), vertexRank: { $0 })
    }
    Benchmark("Routing/ContractionHierarchy/8-distances-forward-chain", configuration: config) { benchmark, index in
        let distances = (0 ..< 8).map { index.shortestDistance(from: $0, to: $0 + n / 2) }
        benchmark.stopMeasurement()
        precondition(distances.allSatisfy { $0 == Double(n / 2) })
    } setup: {
        chain()
    }
    Benchmark("Routing/ContractionHierarchy/8-paths-forward-chain", configuration: config) { benchmark, index in
        let paths = (0 ..< 8).map { index.shortestPath(from: $0, to: $0 + n / 2) }
        benchmark.stopMeasurement()
        for (start, path) in paths.enumerated() {
            precondition(path?.vertices == Array(start ... (start + n / 2)))
        }
    } setup: {
        chain()
    }
}

private func registerRepairBenchmarks(_ config: Benchmark.Configuration) {
    let n = 2_000
    func makeLine() -> WeightedGraph<Int, UInt> {
        WeightedGraph { for i in 0 ..< n { (i, i + 1, 1) } }
    }
    func parallel() -> WeightedGraph<Int, UInt> {
        WeightedGraph { for cost in (1 ... 128).reversed() { (0, 1, UInt(cost)) } }
    }
    Benchmark("Routing/DStarLite/parallel-128", configuration: config) { benchmark, graph in
        let distance = graph.planner(from: 0, to: 1, using: .dStarLite(weight: .value)).distance()
        benchmark.stopMeasurement()
        precondition(distance == 1)
    } setup: {
        parallel()
    }
    Benchmark("Routing/LPAStar/parallel-128", configuration: config) { benchmark, graph in
        let distance = graph.planner(from: 0, to: 1, using: .lpaStar(weight: .value)).distance()
        benchmark.stopMeasurement()
        precondition(distance == 1)
    } setup: {
        parallel()
    }

    func clique() -> WeightedGraph<Int, UInt> {
        WeightedGraph(vertices: Array(0 ... 32)) {
            for i in 0 ..< 32 {
                for j in 0 ..< 32 where i != j { (i, j, 1) }
            }
        }
    }
    Benchmark("Routing/DStarLite/clique-32", configuration: config) { benchmark, graph in
        let distance = graph.planner(from: 32, to: 0, using: .dStarLite(weight: .value)).distance()
        benchmark.stopMeasurement()
        precondition(distance == nil)
    } setup: {
        clique()
    }
    Benchmark("Routing/LPAStar/clique-32", configuration: config) { benchmark, graph in
        let distance = graph.planner(from: 0, to: 32, using: .lpaStar(weight: .value)).distance()
        benchmark.stopMeasurement()
        precondition(distance == nil)
    } setup: {
        clique()
    }

    for source in [0, n - 1] {
        let location = source == 0 ? "start" : "goal"
        Benchmark("Routing/Dijkstra/edit-restore-\(location)", configuration: config) { benchmark, line in
            let edge = line.outgoingEdges(of: source).first!
            let edited = CostDefinition<WeightedGraph<Int, UInt>, UInt>.edge { $0 == edge ? 2 : 1 }
            benchmark.startMeasurement()
            let changed = line.shortestDistance(from: 0, to: n, using: .dijkstra(weight: edited))
            let restored = line.shortestDistance(from: 0, to: n, using: .dijkstra(weight: .value))
            benchmark.stopMeasurement()
            precondition(changed == UInt(n + 1) && restored == UInt(n))
        } setup: {
            makeLine()
        }
        Benchmark("Routing/DStarLite/edit-restore-\(location)", configuration: config) { benchmark, line in
            let edge = line.outgoingEdges(of: source).first!
            let planner = line.planner(from: 0, to: n, using: .dStarLite(weight: .value))
            precondition(planner.distance() == UInt(n))
            benchmark.startMeasurement()
            planner.setCost(2, for: edge)
            let changed = planner.distance()
            planner.restoreCost(for: edge)
            let restored = planner.distance()
            benchmark.stopMeasurement()
            precondition(changed == UInt(n + 1) && restored == UInt(n))
        } setup: {
            makeLine()
        }
        Benchmark("Routing/LPAStar/edit-restore-\(location)", configuration: config) { benchmark, line in
            let edge = line.outgoingEdges(of: source).first!
            let planner = line.planner(from: 0, to: n, using: .lpaStar(weight: .value))
            precondition(planner.distance() == UInt(n))
            benchmark.startMeasurement()
            planner.setCost(2, for: edge)
            let changed = planner.distance()
            planner.restoreCost(for: edge)
            let restored = planner.distance()
            benchmark.stopMeasurement()
            precondition(changed == UInt(n + 1) && restored == UInt(n))
        } setup: {
            makeLine()
        }
    }
}

private func registerParetoBenchmarks(_ config: Benchmark.Configuration) {
    typealias Fan = WeightedGraph<Int, UInt>
    for width in [32, 128] {
        // Opposing costs make every branch nondominated.
        for limit in [1, width] {
            Benchmark("Routing/Pareto/width-\(width)/prefix-\(limit)", configuration: config) { benchmark, graph in
                let fare = CostDefinition<Fan, UInt>.edge { edge in graph[edge] == 0 ? 0 : UInt(width + 1) - graph[edge] }
                benchmark.startMeasurement()
                let paths = graph.paretoPaths(from: 0, to: width + 1, using: .multiObjectiveDijkstra(minimizing: .value, fare))
                let results = Array(paths.prefix(limit))
                benchmark.stopMeasurement()
                precondition(results.count == limit)
                blackHole(results)
            } setup: {
                Fan {
                    for i in 1 ... width {
                        (0, i, UInt(i))
                        (i, width + 1, 0)
                    }
                }
            }
        }
    }
}
