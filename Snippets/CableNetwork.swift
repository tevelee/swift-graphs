// snippet.hide
#if compiler(<6.2) || Optimization
    // snippet.show
    import Graphs

    // The cost of laying cable along each street, in thousands.
    let streets = WeightedGraph<String, UInt>(edges: [
        ("Library", "School", 9), ("School", "Station", 8), ("Library", "Station", 9),
        ("Library", "Market", 4), ("School", "Market", 5), ("Station", "Market", 4), ("Market", "Harbor", 6),
    ])

    let cables = streets.cheapestNetwork(connecting: ["Library", "School", "Station"], weight: .value)!
    for cable in cables.edges {
        print(cable.source, "–", cable.destination)
    }
    print(cables.cost, cables.vertices.contains("Market"))  // 13 true
    // snippet.hide
    precondition(cables.cost == 13 && cables.isOptimal && cables.edges.count == 3)
    precondition(cables.vertices == ["Library", "School", "Station", "Market"])
#endif
