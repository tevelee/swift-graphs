// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    let build = InlineGraph(edges: [
        ("Core", "UI"), ("Core", "Network"),
        ("UI", "App"), ("Network", "App"),
    ])

    @Sendable func compile(_ module: String, linking libraries: [String]) async throws -> String {
        "\(module)(\(libraries.sorted().joined(separator: ", ")))"
    }

    let products = try await build.runInTopologicalOrder(maxConcurrentTasks: 4) { module, dependencies in
        try await compile(module, linking: Array(dependencies.values))
    }
    print(products["App"]!)  // App(Network(Core()), UI(Core()))
    // snippet.hide
    precondition(products["App"] == "App(Network(Core()), UI(Core()))")
#endif
