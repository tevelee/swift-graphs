// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    let build = InlineGraph(edges: [
        ("Core", "UI"), ("Core", "Network"),
        ("UI", "App"), ("Network", "App"),
    ])

    switch build.topologicalGenerationsResult() {
        case .generations(let batches):
            for batch in batches { print(batch.joined(separator: " + ")) }
        case .cycle(let vertices):
            print("Dependency cycle", vertices.joined(separator: " → "))
    }
    // snippet.hide
    precondition(build.topologicalGenerations() == [["Core"], ["UI", "Network"], ["App"]])
    var circular = build
    circular.addEdge(from: "App", to: "Core")
    precondition(circular.topologicalGenerations() == nil)
    precondition(circular.topologicalGenerationsResult() == .cycle(circular.topologicalSort(using: .kahn()).cycleVertices))
#endif
