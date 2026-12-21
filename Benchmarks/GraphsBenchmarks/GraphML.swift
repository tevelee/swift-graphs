import Benchmark
import Graphs

private enum Mark: VertexProperty, EdgeProperty, SerializableProperty {
    static let defaultValue = 0
    static let name = "mark"
}

func registerGraphMLBenchmarks() {
    for keys in [0, 128] {
        for (mode, nodes, edges) in [
            ("structure", false, false),
            ("nodes", true, false),
            ("edges", false, true),
            ("properties", true, true),
        ] {
            Benchmark("Serialization/GraphML/\(mode)/unused-\(keys)") { (benchmark: Benchmark, text: String) in
                var graph = AdjacencyList()
                let formatter = GraphFormatter()
                benchmark.startMeasurement()
                do {
                    if nodes || edges {
                        try formatter.read(
                            text,
                            using: .graphML(),
                            into: &graph,
                            vertexProperties: nodes ? [Mark.self] : [],
                            edgeProperties: edges ? [Mark.self] : []
                        )
                    } else {
                        try formatter.read(text, using: .graphML(), into: &graph)
                    }
                } catch {
                    preconditionFailure("Cannot read GraphML cycle: \(error)")
                }
                benchmark.stopMeasurement()

                let vertices = Array(graph.vertices())
                precondition(vertices.count == 1_024 && graph.edgeCount == vertices.count)
                for (index, edge) in graph.edges().enumerated() {
                    let vertex = vertices[index]
                    precondition(graph.source(of: edge) == vertex)
                    precondition(graph.destination(of: edge) == vertices[(index + 1) % vertices.count])
                    let even = index.isMultiple(of: 2)
                    precondition(graph[vertex][Mark.self] == (nodes ? (even ? 3 : 2) : 0))
                    precondition(graph[edge][Mark.self] == (edges ? (even ? 2 : 4) : 0))
                }
                blackHole(graph)
            } setup: {
                cycleXML(unusedKeys: keys)
            }
        }
    }
}

private func cycleXML(unusedKeys: Int) -> String {
    var text = "<graphml><graph edgedefault='directed'>"
    for index in 0 ..< 1_024 {
        text += "<node id='n\(index)'>"
        if index.isMultiple(of: 2) { text += "<data key='m'>3</data>" }
        text += "</node>"
    }
    for index in 0 ..< 1_024 {
        text += "<edge source='n\(index)' target='n\((index + 1) % 1_024)'>"
        if !index.isMultiple(of: 2) { text += "<data key='m'>4</data>" }
        text += "</edge>"
    }
    text += "</graph>"
    for index in 0 ..< unusedKeys {
        text += "<key id='x\(index)' for='all' attr.name='other\(index)'><default>9</default></key>"
    }
    return text + "<key id='m' for='all' attr.name='mark'><default>2</default></key></graphml>"
}
