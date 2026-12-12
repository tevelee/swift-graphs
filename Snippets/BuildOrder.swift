// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    let build = InlineGraph(edges: [
        ("Core", "UI"), ("Core", "Network"),
        ("UI", "App"), ("Network", "App"),
    ])

    if let batches = build.topologicalGenerations() {
        for batch in batches { print(batch.joined(separator: " + ")) }
    } else if let cycle = build.findCycle() {
        print("Dependency cycle", cycle.vertices.joined(separator: " → "))
    }
    // snippet.hide
    precondition(build.topologicalGenerations() == [["Core"], ["UI", "Network"], ["App"]])
    var circular = build
    circular.addEdge(from: "App", to: "Core")
    precondition(circular.topologicalGenerations() == nil)
    precondition(circular.findCycle() != nil)
#endif
