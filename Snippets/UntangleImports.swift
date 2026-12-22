// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    // Each number says how many places use the import.
    let imports = WeightedGraph<String, UInt>(edges: [
        ("App", "Feed", 12), ("Feed", "Core", 30), ("App", "Profile", 8),
        ("Profile", "Core", 21), ("Core", "Profile", 2), ("Core", "App", 1),
    ])

    let cut = imports.edgesBreakingCycles(weight: .value)
    for edge in cut {
        print("Remove \(edge.source) → \(edge.destination), used \(imports[edge]) times")
    }

    let clean = imports.filterEdges { !cut.contains($0) }
    print(clean.topologicalSort().sortedVertices)  // ["App", "Profile", "Feed", "Core"]
    // snippet.hide
    precondition(cut.map(\.source) == ["Core", "Core"])
    precondition(clean.topologicalSort().sortedVertices.last == "Core")
#endif
