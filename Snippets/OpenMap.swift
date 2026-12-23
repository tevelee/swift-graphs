// snippet.hide
#if compiler(<6.2) || (Serialization && Pathfinding)
    // snippet.show
    import Foundation
    import Graphs

    let url = FileManager.default.temporaryDirectory.appendingPathComponent("roads.graph")

    // Once, for example when you build your app.
    let roads = WeightedGraph<String, UInt> {
        ("Home", "Station", 12)
        ("Station", "Office", 24)
        ("Home", "Office", 55)
    }
    try roads.packed().write(to: url)

    // Whenever you need the graph.
    let map = try PackedGraph<String, UInt>(contentsOf: url)
    if let home = map.vertex(for: "Home"), let office = map.vertex(for: "Office") {
        let route = map.shortestPath(from: home, to: office, weight: .value)
        print(route?.vertices.map { map.key(of: $0) } ?? [])  // ["Home", "Station", "Office"]
    }
    // snippet.hide
    if let home = map.vertex(for: "Home"), let office = map.vertex(for: "Office") {
        precondition(map.shortestPath(from: home, to: office, weight: .value)?.vertices.map { map.key(of: $0) } == ["Home", "Station", "Office"])
    }
    try FileManager.default.removeItem(at: url)
#endif
