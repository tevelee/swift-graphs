import Benchmark
import Graphs

func registerDOTBenchmarks() {
    for kind in ["plain", "decimal", "quoted"] {
        Benchmark("Serialization/DOT/\(kind)") { benchmark, input in
            let (graph, expected) = input
            let formatter = GraphFormatter()
            benchmark.startMeasurement()
            let text = try? formatter.string(from: graph, using: .dot(directed: true))
            benchmark.stopMeasurement()
            precondition(text?.utf8.elementsEqual(expected.utf8) == true)
            blackHole(text)
        } setup: { () -> (InlineGraph<String, SimpleEdge<String>>, String) in
            var graph = InlineGraph<String, SimpleEdge<String>>()
            let names = (0 ..< 8_192).map { index in
                switch kind {
                    case "plain": "v\(index)"
                    case "decimal": "-\(index).25"
                    default: "東京 \(index)"
                }
            }
            for name in names { graph.addVertex(name) }
            for (u, v) in zip(names, names.dropFirst()) { graph.addEdge(from: u, to: v) }

            let ids = names.map { kind == "quoted" ? "\"\($0)\"" : $0 }
            var expected = "digraph G {\n"
            for id in ids { expected += "  \(id);\n" }
            for (u, v) in zip(ids, ids.dropFirst()) { expected += "  \(u) -> \(v);\n" }
            return (graph, expected + "}")
        }
    }
}
