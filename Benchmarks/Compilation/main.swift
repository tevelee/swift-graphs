import Graphs

let station = "Paris"
let trains = InlineGraph(edges: [("London", station), (station, "Rome")])
precondition(trains.shortestDistance(from: "London", to: "Rome", using: .bfs()) == 2)

let routes = WeightedGraph<String, UInt> {
    ("A", "C", 45)
    ("A", "B", 10)
    ("B", "C", 15)
}
let path = routes.shortestPath(from: "A", to: "C", using: .dijkstra(weight: .value))
precondition(path?.vertices == ["A", "B", "C"])
print(station)
