import Graphs

let station = "Paris"
let trains = InlineGraph(edges: [("London", station), (station, "Rome")])
precondition(trains.unweightedDistance(from: "London", to: "Rome") == 2)
precondition(trains.unweightedDistance(from: "Rome", to: "London") == nil)
print(station)
