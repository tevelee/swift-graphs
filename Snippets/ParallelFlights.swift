import Graphs

var flights = AdjacencyList()
let home = flights.addVertex()
let hub = flights.addVertex()
flights.addEdge(from: home, to: hub)
flights.addEdge(from: home, to: hub)
print(flights.outDegree(of: home))  // 2

var routes = AdjacencyMatrix()
let origin = routes.addVertex()
let destination = routes.addVertex()
routes.addEdge(from: origin, to: destination)
routes.addEdge(from: origin, to: destination)
print(routes.outDegree(of: origin))  // 1
print(routes.edge(from: origin, to: destination) != nil)  // true
// snippet.hide
precondition(flights.edgeCount == 2 && flights.outDegree(of: home) == 2)
precondition(routes.edgeCount == 1 && routes.outDegree(of: origin) == 1)
precondition(routes.edge(from: origin, to: destination) != nil)
precondition(routes.edge(from: destination, to: origin) == nil)
