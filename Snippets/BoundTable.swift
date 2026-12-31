import Graphs

let shuttles = InlineGraph(edges: [("Hub", "Pier"), ("Hub", "Park"), ("Park", "Hub")])
let table = shuttles.shortestPathsForAllPairs(repeating: .bfs())
precondition(table.status == .complete)
precondition(table.path(from: "Park", to: "Pier")?.vertices == ["Park", "Hub", "Pier"])
precondition(table.distance(from: "Pier", to: "Hub") == .infinite)

let fromPark = table.shortestPaths(from: "Park")
precondition(fromPark?.tree()?.depth(of: "Pier") == 2)
precondition(fromPark?.path(to: "Hub")?.vertices == ["Park", "Hub"])
precondition(table.eccentricities().center == ["Hub"])
