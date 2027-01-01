// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    let build = InlineGraph(edges: [
        ("Core", "UI"), ("Core", "Network"),
        ("UI", "App"), ("Network", "App"), ("Core", "App"),
    ])

    let order = build.topologicalSort(using: .kahn())
    switch order.generationsResult(in: build) {
        case .generations(let batches):
            for batch in batches { print(batch.joined(separator: " + ")) }
        case .cycle(let vertices):
            print("Dependency cycle", vertices.joined(separator: " → "))
        case .invalidOrder:
            print("Invalid task order")
    }

    let essential = order.transitiveReduction(in: build)
    // snippet.hide
    precondition(essential.map { Array($0.edges()).count } == 4)
    precondition(build.topologicalGenerations() == [["Core"], ["UI", "Network"], ["App"]])
    var circular = build
    circular.addEdge(from: "App", to: "Core")
    precondition(circular.topologicalGenerations() == nil)
    let cycle = circular.topologicalSort(using: .kahn())
    precondition(circular.topologicalSort(using: .kahn()).generationsResult(in: circular) == .cycle(cycle.cycleVertices))
    precondition(cycle.generationsResult(in: circular) == .cycle(cycle.cycleVertices))
    precondition(cycle.transitiveReduction(in: circular) == nil)
#endif
