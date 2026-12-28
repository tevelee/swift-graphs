import Graphs

let roads = InlineGraph(edges: [(0, 1), (0, 1)])
    .indexingIncomingEdges()
    .undirected()
let keys = Set(roads.edges().map(roads.edgeIdentity))
print(roads.edgeCount, keys.count)  // 2 1
print(roads.isCyclic())  // true

var tolls = KeyedGraph<Int, NoValue, Int>()
tolls.addVertex(0)
tolls.addVertex(1)
tolls.addEdge(from: 0, to: 1, value: 5)
tolls.addEdge(from: 0, to: 1, value: 5)

let bridges = tolls.undirected()
let bridgeKeys = Set(bridges.edges().map(bridges.edgeIdentity))
print(bridges.edgeCount, bridgeKeys.count)  // 2 2
// snippet.hide
precondition(roads.edgeCount == 2 && keys.count == 1)
precondition(roads.induced(by: [1, 0]).edgeCount == 2)
precondition(roads.isCyclic() && roads.eulerian.hasCycle())
precondition(bridges.edgeCount == 2 && bridgeKeys.count == 2)
precondition(bridges.isCyclic() && bridges.eulerian.hasCycle())
