// snippet.hide
#if compiler(<6.2) || Advanced
    // snippet.show
    import Graphs

    let streets = WeightedGraph<String, UInt>(edges: [
        ("Depot", "Mill", 4), ("Mill", "Square", 3), ("Square", "Church", 4), ("Church", "Depot", 3),
        ("Mill", "School", 6), ("School", "Park", 3), ("Park", "Square", 6),
    ])

    let tour = streets.undirected().shortestTourOfEdges(startingAt: "Depot", weight: .value)!
    print(tour.path.vertices.joined(separator: " → "))
    print(tour.cost, tour.repeatedEdges.count)  // 32 1, because Mill–Square is driven twice
    // snippet.hide
    precondition(tour.cost == 32 && tour.repeatedEdges.count == 1 && tour.isOptimal)
    precondition(tour.path.vertices.first == "Depot" && tour.path.vertices.last == "Depot")
#endif
