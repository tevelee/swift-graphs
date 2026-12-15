import Graphs

// The base cannot list its vertices. The selection supplies the list and restricts incidence.
var reads = 0
let integers = LazyIncidenceGraph { (n: Int) in
    reads += 1
    return [n + 1, n + 2]
}
let window = integers.induced(by: 0 ... 5)
precondition(window.vertices() == Array(0 ... 5) && reads == 0)
precondition(window.pathCount(from: 0, to: 5) == 8)
precondition(Array(window.successors(of: 4)) == [5])
print("Paths from 0 to 5 in the finite window", window.pathCount(from: 0, to: 5)!)

// Distinguish an exact path, its chords, and the isolated vertices of the spanning subgraph.
let base = WeightedGraph<String, UInt>(vertices: ["X"]) {
    ("A", "B", 1)
    ("B", "C", 1)
    ("A", "C", 9)
}
let graph = base.undirected()
let path = graph.shortestPath(from: "C", to: "A", weight: .value)!
let region = graph.induced(by: path.vertices)
let route = graph.induced(byEdges: path.edges)
let spanning = graph.retainingEdges(path.edges)
precondition((region.vertexCount, region.edgeCount) == (3, 3))
precondition((route.vertexCount, route.edgeCount) == (3, 2))
precondition((spanning.vertexCount, spanning.edgeCount) == (4, 2))
precondition(route.isTree() && !spanning.isTree())
print("Edges in region and route", region.edgeCount, route.edgeCount)
print("Components when retaining isolates", spanning.connectedComponents().componentCount)

let cut = window.edgesLeaving()
precondition(cut.count == 3 && Set(cut.compactMap(integers.destination)) == [6, 7])

let ordered = window.acyclicView()!.induced(by: [5, 2, 0, 1])
precondition(ordered.vertices() == [5, 2, 0, 1])
precondition(Array(ordered.topologicalOrder) == [0, 1, 2, 5])

// Supplying a vertex list preserves acyclicity. Its order may point backward.
func tips<G: DirectedAcyclicGraph & VertexListGraph>(_ graph: G) -> [G.VertexDescriptor] {
    graph.vertices().filter { graph.isSink(vertex: $0) }
}
let binary = LazyTree(root: 1) { n in [2 * n, 2 * n + 1] }
let forest = binary.induced(by: [6, 2, 3, 4, 5])
precondition(tips(forest) == [6, 4, 5])
let checked = forest.acyclicView()!
precondition(checked.topologicalOrder.firstIndex(of: 3)! < checked.topologicalOrder.firstIndex(of: 6)!)

checkSelections()
checkIncidences()
