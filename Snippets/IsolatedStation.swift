import Graphs

let departures = ["A": ["B", "C"], "B": ["C"]]
let graph = InlineGraph(vertices: ["A", "B", "C", "D"]) { departures[$0, default: []] }
print(graph.vertexCount)  // 4
if let path = graph.shortestPath(from: "A", to: "C") {
    print(path.vertices)  // ["A", "C"]
}
// snippet.hide
precondition(graph.vertexCount == 4)
precondition(graph.shortestPath(from: "A", to: "C")?.vertices == ["A", "C"])
precondition(graph.shortestPath(from: "A", to: "D") == nil)
