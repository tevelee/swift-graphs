import Graphs

let trains = InlineGraph(edges: [("London", "Paris"), ("Paris", "Rome")])
let rides = trains.unweightedDistance(from: "London", to: "Rome")
precondition(rides == 2)
print(rides ?? 0)
precondition(trains.unweightedDistance(from: "Rome", to: "London") == nil)
