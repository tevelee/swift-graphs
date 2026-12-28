import Graphs

let trains = InlineGraph(edges: [("London", "Paris"), ("Paris", "Rome")])
if let rides = trains.shortestDistance(from: "London", to: "Rome") {
    print(rides)  // 2
}
// snippet.hide
precondition(trains.shortestDistance(from: "London", to: "Rome") == 2)
precondition(trains.shortestDistance(from: "Rome", to: "London") == nil)
