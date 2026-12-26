import Benchmark
import Graphs

func registerKeyedEdgeRemovalBenchmarks() {
    // Compare shifting every survivor with removing the last entry in both rows.
    for newestFirst in [false, true] {
        Benchmark("Storage/KeyedGraph/removeEdge/newestFirst=\(newestFirst)") { benchmark in
            var graph = KeyedGraph<Int, NoValue, Int>()
            graph.addVertex(0)
            graph.addVertex(1)
            var edges: [KeyedEdge<Int>] = []
            for value in 0 ..< 4_096 {
                if let edge = graph.addEdge(from: 0, to: 1, value: value) { edges.append(edge) }
            }
            precondition(edges.count == 4_096)
            if newestFirst { edges.reverse() }
            benchmark.startMeasurement()
            for edge in edges { graph.remove(edge: edge) }
            benchmark.stopMeasurement()
            precondition(graph.edgeCount == 0 && graph.outDegree(of: 0) == 0 && graph.inDegree(of: 1) == 0)
            blackHole(graph)
        }
    }
}
