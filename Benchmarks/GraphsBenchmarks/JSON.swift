import Benchmark
import Graphs

private enum Number: VertexProperty, EdgeProperty { static let defaultValue = -1 }
private enum Label: VertexProperty, EdgeProperty { static let defaultValue = "" }
private enum Note: VertexProperty, EdgeProperty { static let defaultValue: String? = nil }

private enum Selection: String, CaseIterable {
    case integer, string, optional, mixed

    var properties: [any GraphProperty.Type] {
        switch self {
            case .integer: [Number.self]
            case .string: [Label.self]
            case .optional: [Note.self]
            case .mixed: [Number.self, Label.self, Note.self]
        }
    }
}

func registerJSONBenchmarks() {
    for selection in Selection.allCases {
        Benchmark("Serialization/JSON/read/\(selection.rawValue)") { (benchmark: Benchmark, text: String) in
            var graph = AdjacencyList()
            let formatter = GraphFormatter()
            let properties = selection.properties
            benchmark.startMeasurement()
            try formatter.read(text, using: .json(), into: &graph, vertexProperties: properties, edgeProperties: properties)
            benchmark.stopMeasurement()
            JSONCycle.check(graph, selection: selection)
        } setup: {
            try JSONCycle(selection).text
        }

        Benchmark("Serialization/JSON/write/\(selection.rawValue)") { (benchmark: Benchmark, cycle: JSONCycle) in
            let formatter = GraphFormatter()
            let properties = selection.properties
            benchmark.startMeasurement()
            let output = try formatter.string(from: cycle.graph, using: .json(prettyPrint: false), vertexProperties: properties, edgeProperties: properties)
            benchmark.stopMeasurement()
            precondition(output.utf8.elementsEqual(cycle.text.utf8))
        } setup: {
            try JSONCycle(selection)
        }
    }
}

private struct JSONCycle {
    let graph: AdjacencyList
    let text: String

    init(_ selection: Selection) throws {
        var graph = AdjacencyList()
        let vertices = (0 ..< 1_024).map { index in
            graph.addVertex {
                $0[Number.self] = index
                $0[Label.self] = "Budapest \(index)"
                $0[Note.self] = "café"
            }
        }
        for index in vertices.indices {
            graph.addEdge(from: vertices[index], to: vertices[(index + 1) % vertices.count]) {
                $0[Number.self] = index + 1
                $0[Label.self] = "Győr \(index)"
                $0[Note.self] = "via \"Győr\""
            }
        }
        self.graph = graph
        let formatter = GraphFormatter()
        let properties = selection.properties
        text = try formatter.string(from: graph, using: .json(prettyPrint: false), vertexProperties: properties, edgeProperties: properties)
        var copy = AdjacencyList()
        let all = Selection.mixed.properties
        try formatter.read(text, using: .json(), into: &copy, vertexProperties: all, edgeProperties: all)
        Self.check(copy, selection: selection)
    }

    static func check(_ copy: AdjacencyList, selection: Selection) {
        let vertices = Array(copy.vertices())
        precondition(vertices.count == 1_024 && copy.edgeCount == vertices.count)
        let numbers = selection == .integer || selection == .mixed
        let labels = selection == .string || selection == .mixed
        let notes = selection == .optional || selection == .mixed
        for (index, edge) in copy.edges().enumerated() {
            let vertex = vertices[index]
            precondition(copy.source(of: edge) == vertex)
            precondition(copy.destination(of: edge) == vertices[(index + 1) % vertices.count])
            precondition(copy[vertex][Number.self] == (numbers ? index : -1))
            precondition(copy[edge][Number.self] == (numbers ? index + 1 : -1))
            precondition(copy[vertex][Label.self] == (labels ? "Budapest \(index)" : ""))
            precondition(copy[edge][Label.self] == (labels ? "Győr \(index)" : ""))
            precondition(copy[vertex][Note.self] == (notes ? "café" : nil))
            precondition(copy[edge][Note.self] == (notes ? "via \"Győr\"" : nil))
        }
    }
}
