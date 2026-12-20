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
            Benchmark("Memoization/PairedRows/\(label)") { benchmark, fixture in
                fixture.workload.measurePairedRows(benchmark, graph: fixture.graph)
            } setup: {
                let graph = Chain().memoized(capacity: capacity)
                for key in 0 ..< capacity {
                    _ = graph.outDegree(of: key)
                    _ = graph.inDegree(of: key)
                }
                return (workload: CacheWorkload(capacity: capacity, replace: replace), graph: graph)
            }
        }
    }
}

// Edge n goes from n - 1 to n. Each direction has its own one-edge row.
private struct Chain: BidirectionalGraph {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int

    func outgoingEdges(of vertex: Int) -> [Int] { [vertex + 1] }
    func incomingEdges(of vertex: Int) -> [Int] { [vertex] }
    func source(of edge: Int) -> Int? { edge - 1 }
    func destination(of edge: Int) -> Int? { edge }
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

    func measurePairedRows(_ benchmark: Benchmark, graph: MemoizedGraph<Chain>) {
        var outgoing = 0
        var incoming = 0
        benchmark.startMeasurement()
        for key in keys {
            outgoing += graph.outgoingEdges(of: key)[0]
            incoming += graph.incomingEdges(of: key)[0]
        }
        benchmark.stopMeasurement()
        precondition(outgoing == checksum)
        precondition(incoming == checksum - keys.count)
    }
}
