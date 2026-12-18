import Graphs

let shuttles = InlineGraph(edges: [
    ("Center", "Junction"), ("Junction", "Airport"), ("Airport", "Hotel"),
])
let rides = try shuttles.withTaskCancellation { network in
    let arrivals = network.indexingIncomingEdges()
    return arrivals.reversed().unweightedDistances(from: "Airport")
}
print(rides["Center"] == 2)  // true
print(rides["Hotel"] == nil)  // true
// snippet.hide
precondition(rides == ["Airport": 0, "Junction": 1, "Center": 2])
