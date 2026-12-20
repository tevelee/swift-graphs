import Benchmark
import Graphs

func registerStringKeyLookupBenchmarks() {
    for length in [8, 256] {
        for reverse in [false, true] {
            for warm in [false, true] {
                let name = "StringKeyLookup/length-\(length)/\(reverse ? "reversed" : "direct")/\(warm ? "repeated" : "after-traversal")"
                Benchmark(name) { (benchmark: Benchmark, keys: [String]) in
                    let ring = StringRing(keys)
                    let ordered = ring.orderingOutgoingEdges(by: <)
                    if reverse {
                        measure(benchmark, ordered.reversed().memoized(), ring: ring, reverse: true, warm: warm)
                    } else {
                        measure(benchmark, ordered.memoized(), ring: ring, reverse: false, warm: warm)
                    }
                } setup: {
                    let prefix = String(repeating: "a", count: length - 4)
                    return (1_000 ..< 2_024).map { prefix + String($0) }
                }
            }
        }
    }
}

// One edge per row keeps the scan length fixed while the cost of hashing
// the row key varies. Edge i goes from key i to the following key.
private final class StringRing: BidirectionalGraph {
    typealias VertexDescriptor = String
    typealias EdgeDescriptor = Int

    let keys: [String]
    let indices: [String: Int]
    var rows = 0
    var endpoints = 0

    init(_ keys: [String]) {
        self.keys = keys
        indices = Dictionary(uniqueKeysWithValues: zip(keys, keys.indices))
    }

    func outgoingEdges(of vertex: String) -> [Int] {
        guard let index = indices[vertex] else { return [] }
        rows += 1
        return [index]
    }

    func incomingEdges(of vertex: String) -> [Int] {
        guard let index = indices[vertex] else { return [] }
        rows += 1
        return [(index + keys.count - 1) % keys.count]
    }

    func source(of edge: Int) -> String? {
        endpoints += 1
        return keys[edge]
    }

    func destination(of edge: Int) -> String? {
        endpoints += 1
        return keys[(edge + 1) % keys.count]
    }
}

private func measure<G: BidirectionalGraph & EdgeLookupGraph>(
    _ benchmark: Benchmark,
    _ graph: MemoizedGraph<G>,
    ring: StringRing,
    reverse: Bool,
    warm: Bool
) where G.VertexDescriptor == String, G.EdgeDescriptor == Int {
    let keys = ring.keys
    let queries: [(source: String, destination: String)] = keys.indices.map { index in
        let next = keys[(index + 1) % keys.count]
        return reverse ? (next, keys[index]) : (keys[index], next)
    }
    for index in keys.indices {
        let row = reverse ? graph.incomingEdges(of: keys[index]) : graph.outgoingEdges(of: keys[index])
        precondition(row == [index])
    }
    if warm {
        for (index, query) in queries.enumerated() {
            precondition(graph.edge(from: query.source, to: query.destination) == index)
        }
    }
    precondition(ring.endpoints == (warm ? keys.count : 0))
    var answers: [Int?] = Array(repeating: nil, count: keys.count)
    benchmark.startMeasurement()
    for index in queries.indices {
        let query = queries[index]
        answers[index] = graph.edge(from: query.source, to: query.destination)
    }
    benchmark.stopMeasurement()
    for index in keys.indices { precondition(answers[index] == index) }
    precondition(ring.rows == keys.count && ring.endpoints == keys.count)
}
