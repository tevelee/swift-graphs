import Benchmark
import Graphs

private let vertexCount = 10_000

private func ring() -> InlineGraph<Int, SimpleEdge<Int>> {
    InlineGraph(vertices: 0 ..< vertexCount) { vertex in
        let next = (vertex + 1) % vertexCount
        return [next, next]
    }
}

private func interleavedPartition(_ count: Int) -> VertexPartition<Int> {
    let groups = (0 ..< count).map { Array(stride(from: $0, to: vertexCount, by: count)) }
    return VertexPartition(groups: groups)
}

func registerVertexPartitionBenchmarks() {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)
    for count in [1, 100, vertexCount] {
        let size = vertexCount / count
        let groups = (0 ..< count).map { Array(($0 * size) ..< (($0 + 1) * size)) }

        Benchmark("Partitions/Index/\(count)-groups", configuration: configuration) { benchmark in
            benchmark.startMeasurement()
            let partition = VertexPartition(groups: groups)
            benchmark.stopMeasurement()

            precondition(partition.vertexToGroup.count == vertexCount)
            for vertex in 0 ..< vertexCount {
                precondition(partition.groupIndex(for: vertex) == vertex / size)
            }
        }

        Benchmark("Partitions/Reduce/\(count)-groups", configuration: configuration) { benchmark, fixture in
            let (graph, partition) = fixture
            benchmark.startMeasurement()
            let result = graph.quotient(by: partition, initialEdgeValue: 0) { total, _ in total += 1 }
            benchmark.stopMeasurement()

            precondition(result.vertexCount == count)
            precondition(result.edgeCount == (count == 1 ? 0 : count))
            for group in groups.indices {
                precondition(result[group] == groups[group])
                if count == 1 { continue }
                let edges = result.edges(from: group, to: (group + 1) % count)
                precondition(edges.count == 1 && result[edges[0]] == 2)
            }
        } setup: {
            (ring(), VertexPartition(groups: groups))
        }
    }

    // Interleaving the groups makes every edge cross a group boundary.
    for count in [2, 100] {
        Benchmark("Partitions/Collect/\(count)-groups", configuration: configuration) { benchmark, fixture in
            let (graph, partition) = fixture
            benchmark.startMeasurement()
            let result = graph.quotient(by: partition)
            benchmark.stopMeasurement()

            precondition(result.vertexCount == count && result.edgeCount == count)
            for group in 0 ..< count {
                let edges = result.edges(from: group, to: (group + 1) % count)
                precondition(edges.count == 1)
                let originals = result[edges[0]]
                precondition(originals.count == 2 * (vertexCount / count))
                for (offset, edge) in originals.enumerated() {
                    let source = group + (offset / 2) * count
                    precondition(edge.source == source && edge.destination == (source + 1) % vertexCount)
                }
            }
        } setup: {
            (ring(), interleavedPartition(count))
        }
    }
}
