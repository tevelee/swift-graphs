import Graphs

let rides = [("Mill", "Park"), ("Park", "Dock"), ("Mill", "Park")]

var trips = WeightedGraph<String, Int>()
for (start, end) in rides { trips[from: start, to: end, default: 0] += 1 }

print(trips[from: "Mill", to: "Park"]!)  // 2
trips.updateFirstEdge(from: "Dock", to: "Mill", value: 5)  // adds the edge
trips.removeEdges(from: "Park", to: "Dock")  // removes it
// snippet.hide
precondition(trips[from: "Mill", to: "Park"] == 2 && trips[from: "Dock", to: "Mill"] == 5)
precondition(trips[from: "Park", to: "Dock"] == nil && trips.edgeCount == 2)
