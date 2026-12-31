import Graphs

let station = "Paris"
let trains = InlineGraph(edges: [("London", station), (station, "Rome")])
precondition(trains.shortestDistance(from: "London", to: "Rome") == 2)
precondition(trains.shortestDistance(from: "Rome", to: "London") == nil)
print(station)
