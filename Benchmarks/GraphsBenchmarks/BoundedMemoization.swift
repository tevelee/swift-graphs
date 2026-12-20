import Benchmark
import Graphs

func registerBoundedMemoizationBenchmarks() {
    for capacity: Int? in [nil, 1, 128] {
        let size = capacity ?? 128
        let label = capacity.map(String.init) ?? "unbounded"
        Benchmark("Memoization/Binary/left-\(label)") { benchmark, fixture in
            fixture.workload.measure(benchmark) { fixture.graph.leftEdge(of: $0)?.destination ?? 0 }
        } setup: {
            let tree = LazyBinaryTree(root: 0) { ($0 + 1, nil) }
            let graph = capacity.map { tree.memoized(capacity: $0) } ?? tree.memoized()
            for key in 0 ..< size { _ = graph.binaryEdges(of: key) }
            return (workload: CacheWorkload(capacity: size, replace: false), graph: graph)
        }
    }

    for capacity in [1, 16, 4_096] {
        for replace in [false, true] {
            let label = "\(replace ? "replace" : "hit")-\(capacity)"
            Benchmark("Memoization/PropertyMap/\(label)") { benchmark, fixture in
                fixture.workload.measure(benchmark) { fixture.map[$0] }
            } setup: {
                let map = ComputedPropertyMap { (key: Int) in key + 1 }.memoized(capacity: capacity)
                for key in 0 ..< capacity { _ = map[key] }
                return (workload: CacheWorkload(capacity: capacity, replace: replace), map: map)
            }
            Benchmark("Memoization/Graph/\(label)") { benchmark, fixture in
                fixture.workload.measure(benchmark) { fixture.graph.outgoingEdges(of: $0)[0].destination }
            } setup: {
                let graph = LazyIncidenceGraph { (key: Int) in [key + 1] }.memoized(capacity: capacity)
                for key in 0 ..< capacity { _ = graph.outDegree(of: key) }
                return (workload: CacheWorkload(capacity: capacity, replace: replace), graph: graph)
            }
        }
    }
}

private struct CacheWorkload: Sendable {
    let keys: [Int]
    let checksum: Int

    init(capacity: Int, replace: Bool) {
        // An odd stride permutes every power-of-two fixture. The second pass
        // restores both the original resident keys and their recency order.
        let first = (0 ..< capacity).map { replace ? $0 + capacity : ($0 * 139 + capacity / 8) % capacity }
        let cycle = first + Array(0 ..< capacity)
        keys = Array(Array(repeating: cycle, count: 8_192 / cycle.count).joined())
        checksum = keys.reduce(0, +) + keys.count
    }

    func measure(_ benchmark: Benchmark, read: (Int) -> Int) {
        var total = 0
        benchmark.startMeasurement()
        for key in keys { total += read(key) }
        benchmark.stopMeasurement()
        precondition(total == checksum)
    }
}
