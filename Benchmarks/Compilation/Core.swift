import Graphs

let station = "Paris"
let trains = InlineGraph(edges: [("London", station), (station, "Rome")])
precondition(trains.shortestDistance(from: "London", to: "Rome", using: .bfs()) == 2)
precondition(trains.shortestDistance(from: "Rome", to: "London", using: .bfs()) == nil)
let stops = Array(trains.search(from: "London", using: .bfs()).map(\.currentVertex))
let returning = trains.traverse(from: "London", using: .dfs(order: .postorder)).vertices
precondition(stops == ["London", station, "Rome"] && returning == Array(stops.reversed()))
print(station)
