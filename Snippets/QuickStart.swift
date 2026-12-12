import Graphs

let trains = InlineGraph(edges: [("London", "Paris"), ("Paris", "Rome")])
if let rides = trains.unweightedDistance(from: "London", to: "Rome") {
    print(rides)  // 2
}
// snippet.hide
precondition(trains.unweightedDistance(from: "London", to: "Rome") == 2)
precondition(trains.unweightedDistance(from: "Rome", to: "London") == nil)
