import Graphs

let station = "Paris"
let trains = InlineGraph(edges: [("London", station), (station, "Rome")])
precondition(trains.unweightedDistance(from: "London", to: "Rome") == 2)

var routes = KeyedGraph<String, NoValue, UInt>()
for stop in ["A", "B", "C"] { routes.addVertex(stop) }
routes.addEdge(from: "A", to: "C", value: 45)
routes.addEdge(from: "A", to: "B", value: 10)
routes.addEdge(from: "B", to: "C", value: 15)
let path = routes.shortestPath(from: "A", to: "C", using: .dijkstra(weight: .value))
precondition(path?.vertices == ["A", "B", "C"])
print(station)
