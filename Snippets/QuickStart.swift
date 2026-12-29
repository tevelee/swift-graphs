import Graphs

let trains = InlineGraph(edges: [("London", "Paris"), ("Paris", "Rome")])
if let rides = trains.shortestDistance(from: "London", to: "Rome", using: .bfs()) {
    print(rides)  // 2
}
// snippet.hide
precondition(trains.shortestDistance(from: "London", to: "Rome", using: .bfs()) == 2)
precondition(trains.shortestDistance(from: "Rome", to: "London", using: .bfs()) == nil)
