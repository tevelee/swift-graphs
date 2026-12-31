import Graphs

let shuttles = InlineGraph(edges: [
    ("Hub", "Park"), ("Park", "Pier"),
    ("Hub", "Market"), ("Market", "Pier"),
])

let routes = shuttles.bound.shortestPaths(from: "Hub")
precondition(routes.distance(to: "Pier") == .finite(2))
precondition(routes.path(to: "Park")?.vertices == ["Hub", "Park"])
precondition(routes.shortestPath(where: { $0 == "Park" || $0 == "Pier" })?.destination == "Park")
precondition(routes.tree()?.depth(of: "Pier") == 2)

let alternatives = shuttles.bound.shortestPaths(from: "Hub", using: .bfs().recordingAllPredecessors())
precondition(alternatives.pathCount(to: "Pier") == 2)
let viaMarket = alternatives.paths(to: "Pier").first { $0.vertices.contains("Market") }
precondition(viaMarket?.vertices == ["Hub", "Market", "Pier"])
