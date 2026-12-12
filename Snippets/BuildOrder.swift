// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    var imports = KeyedGraph<String, Void, Void>()
    for module in ["App", "UI", "Network", "Core"] {
        imports[module] = ()
    }
    imports.addEdge(from: "App", to: "UI", value: ())
    imports.addEdge(from: "App", to: "Network", value: ())
    imports.addEdge(from: "UI", to: "Core", value: ())
    imports.addEdge(from: "Network", to: "Core", value: ())

    let build = imports.reversed()
    if let batches = build.topologicalGenerations() {
        for batch in batches { print(batch.joined(separator: " + ")) }
    } else if let cycle = build.findCycle() {
        print("Dependency cycle", cycle.vertices.joined(separator: " → "))
    }
    // snippet.hide
    precondition(build.topologicalGenerations() == [["Core"], ["UI", "Network"], ["App"]])
    imports.addEdge(from: "Core", to: "App", value: ())
    precondition(imports.reversed().topologicalGenerations() == nil)
    precondition(imports.reversed().findCycle() != nil)
#endif
