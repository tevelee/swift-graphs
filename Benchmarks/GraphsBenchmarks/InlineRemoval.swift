import Benchmark
import Graphs

func registerInlineRemovalBenchmarks() {
    // Build fresh storage outside the measurement so each removal owns its rows.
    let size = 32_768
    for present in [true, false] {
        Benchmark("Storage/InlineGraph/removeVertex/present=\(present)") { benchmark in
            var graph = InlineGraph(vertices: 0 ..< size) { [($0 + 1) % size] }
            benchmark.startMeasurement()
            graph.remove(vertex: present ? size - 1 : size)
            benchmark.stopMeasurement()
            precondition(graph.vertexCount == (present ? size - 1 : size))
            precondition(graph.edgeCount == (present ? size - 2 : size))
            blackHole(graph)
        }
    }

    for distinct in [1, 32_768] {
        Benchmark("Storage/InlineGraph/removeEdge/destinations=\(distinct)") { benchmark in
            var graph = InlineGraph(vertices: [0]) { _ in (0 ..< size).map { $0 % distinct } }
            let edge = SimpleEdge(source: 0, destination: distinct / 2)
            benchmark.startMeasurement()
            graph.remove(edge: edge)
            benchmark.stopMeasurement()
            precondition(graph.outDegree(of: 0) == size - size / distinct)
            blackHole(graph)
        }
    }

    // Hold the number of removed edges fixed while varying how many rows empty.
    for sources in [64, size] {
        Benchmark("Storage/InlineGraph/removeVertex/sources=\(sources)") { benchmark in
            var graph = InlineGraph(vertices: 0 ..< sources) { _ in
                Array(repeating: sources, count: size / sources)
            }
            benchmark.startMeasurement()
            graph.remove(vertex: sources)
            benchmark.stopMeasurement()
            precondition(graph.vertexCount == sources && graph.edgeCount == 0)
            precondition(graph.vertices().allSatisfy { graph.outgoingEdges(of: $0).capacity == 0 })
            blackHole(graph)
        }
    }
}
