// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    let network = WeightedGraph<String, Int> {
        ("S", "A", 2)
        ("S", "B", 1)
        ("A", "C", 3)
        ("B", "C", 4)
        ("A", "T", 1)
        ("C", "T", -1)
        ("S", "T", 2)
    }

    if let dag = network.acyclicView(),
        let shortest = dag.shortestDistances(from: "S", weight: .value),
        let longest = dag.longestDistances(from: "S", weight: .value),
        let counts = dag.pathCounts(from: "S"),
        let critical = dag.longestPathSubgraph(from: "S", to: "T", weight: .value),
        let prefixes = critical.pathCounts(from: "S"),
        let suffixes = critical.reversed().pathCounts(from: "T"),
        let total = prefixes["T"]
    {
        let mandatory = critical.topologicalOrder.filter { vertex in
            prefixes[vertex, default: 0] * suffixes[vertex, default: 0] == total
        }
        print(counts["T", default: 0])  // 4
        print(shortest["T", default: 0], longest["T", default: 0])  // 2 4
        print(total)  // 2
        print(Array(mandatory))  // ["S", "C", "T"]
        // snippet.hide
        precondition(shortest["T"] == 2 && longest["T"] == 4 && counts["T"] == 4)
        precondition(total == 2 && Array(mandatory) == ["S", "C", "T"])
        precondition(dag.transitiveReduction()?.pathCount(from: "S", to: "T") == 2)
        var distances = DictionaryPropertyMap<String, Int?>(defaultValue: nil)
        var examined = 0
        let complete = dag.shortestDistances(
            from: "S",
            storingIn: &distances,
            using: .dag(weight: .value).observing(.edgeExamined) { _ in
                examined += 1
            }
        )
        precondition(complete && distances["T"] == 2 && examined == 7)
        // snippet.show
    }
    // snippet.hide
    else {
        preconditionFailure("Expected a complete row and at least one path")
    }
#endif
