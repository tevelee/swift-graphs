import Graphs
import InlineSnapshotTesting
import Testing

struct OutputTests {
    private enum Label: VertexProperty, SerializableProperty {
        static let name = "label"
        static let defaultValue = ""
    }

    @Test func parallelEdges() throws {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0[Label.self] = "A & B" }
        let b = graph.addVertex { $0[Label.self] = "C" }
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: a, to: b)
        let formatter = GraphFormatter()
        let dot = try formatter.string(
            from: graph,
            using: .dot(graphName: "Night trains", graphAttributes: ["rankdir": "LR", "label": "A → C"]),
            vertexProperties: [Label.self]
        )
        let xml = try formatter.string(from: graph, using: .graphML(includeSchema: false), vertexProperties: [Label.self])
        assertInlineSnapshot(of: dot, as: .lines, record: .never) {
            """
            digraph "Night trains" {
              graph [label="A → C", rankdir="LR"];
              v0 [label="A & B"];
              v1 [label="C"];
              v0 -> v1;
              v0 -> v1;
            }
            """
        }
        assertInlineSnapshot(of: xml, as: .lines, record: .never) {
            """
            <?xml version="1.0" encoding="UTF-8"?>
            <graphml>
              <key id="d0" for="node" attr.name="label" attr.type="string"/>
              <graph edgedefault="directed">
                <node id="v0">
                  <data key="d0">A &amp; B</data>
                </node>
                <node id="v1">
                  <data key="d0">C</data>
                </node>
                <edge source="v0" target="v1">
                </edge>
                <edge source="v0" target="v1">
                </edge>
              </graph>
            </graphml>
            """
        }
    }

    @Test func breadthFirstBackEdge() {
        let graph = InlineGraph(edges: [(0, 1), (1, 0)])
        var events: [String] = []
        let visits = graph.search(from: 0, using: .bfs().observing { event in
            switch event {
            case .vertexDiscovered(let vertex): events.append("discover \(vertex)")
            case .vertexExamined(let vertex): events.append("examine \(vertex)")
            case .vertexFinished(let vertex): events.append("finish \(vertex)")
            case .edgeExamined: events.append("read edge")
            case .treeEdgeTraversed: events.append("tree edge")
            case .blackTargetEdgeTraversed: events.append("finished target")
            case .grayTargetEdgeTraversed: events.append("queued target")
            case .nonTreeEdgeTraversed: events.append("non-tree edge")
            @unknown default: events.append("unknown event")
            }
        })
        #expect(events.isEmpty)
        _ = Array(visits)
        assertInlineSnapshot(of: events.joined(separator: "\n"), as: .lines, record: .never) {
            """
            discover 0
            examine 0
            read edge
            discover 1
            tree edge
            finish 0
            examine 1
            read edge
            finished target
            non-tree edge
            finish 1
            """
        }
    }
}
