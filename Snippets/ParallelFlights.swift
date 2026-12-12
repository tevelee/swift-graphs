import Graphs

var flights = AdjacencyList()
let home = flights.addVertex()
let hub = flights.addVertex()
flights.addEdge(from: home, to: hub)
flights.addEdge(from: home, to: hub)
precondition(flights.edgeCount == 2 && flights.outDegree(of: home) == 2)
