import Benchmark
import Graphs

func registerDOTReaderBenchmarks() {
    for depth in [0, 256] {
        Benchmark("Serialization/DOT/read-path-depth-\(depth)") { (benchmark: Benchmark, text: String) in
            var graph = AdjacencyList()
            let formatter = GraphFormatter()
            benchmark.startMeasurement()
            do {
                try formatter.read(text, using: .dot(), into: &graph)
            } catch {
                preconditionFailure("Cannot read DOT path: \(error)")
            }
            benchmark.stopMeasurement()

            let vertices = Array(graph.vertices())
            precondition(vertices.count == 2_049 && graph.edgeCount == 2_048)
            for (index, edge) in graph.edges().enumerated() {
                precondition(graph.source(of: edge) == vertices[index])
                precondition(graph.destination(of: edge) == vertices[index + 1])
            }
            blackHole(graph)
        } setup: {
            let path = (0 ..< 2_048).map { "v\($0) -> v\($0 + 1);" }.joined()
            let defaults = "node [color=red, shape=box]; edge [label=x, weight=3];"
            let opening = String(repeating: "{", count: depth)
            let closing = String(repeating: "}", count: depth)
            return "digraph { \(defaults)\(opening)\(path)\(closing) }"
        }
    }
}
