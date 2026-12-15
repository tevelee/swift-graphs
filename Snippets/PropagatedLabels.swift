// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    let modules = WeightedGraph<String, Int> {
        ("Core", "Network", 3)
        ("Core", "UI", 2)
        ("Network", "App", 1)
        ("UI", "App", 4)
    }

    if let dag = modules.acyclicView() {
        let dependents = dag.reversed().propagated(
            initial: { Set([$0]) },
            along: { labels, _ in labels },
            combining: { $0.union($1) }
        )
        print(dependents?["Core"]?.sorted() ?? [])  // ["App", "Core", "Network", "UI"]

        var ready = DictionaryPropertyMap<String, Int>(defaultValue: 0)
        ready["Core"] = 5
        let complete = dag.propagate(
            storingIn: &ready,
            along: { time, edge in time + dag[edge] },
            combining: max
        )
        if complete { print(ready["App"]) }  // 11
        // snippet.hide
        precondition(dependents?["Core"] == ["App", "Core", "Network", "UI"])
        precondition(complete && ready["App"] == 11)
        // snippet.show
    }
    // snippet.hide
    else {
        preconditionFailure("Expected an acyclic dependency graph")
    }
#endif
