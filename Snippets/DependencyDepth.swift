// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    // Count edges on the longest chain ending at each vertex.
    func depths<G: TopologicallyOrderedGraph>(_ graph: G) -> [G.VertexDescriptor: Int]
    where G.VertexDescriptor: Hashable {
        var result: [G.VertexDescriptor: Int] = [:]
        for u in graph.topologicalOrder {
            let depth = result[u] ?? 0
            result[u] = depth
            for v in graph.successors(of: u) {
                result[v] = max(result[v] ?? 0, depth + 1)
            }
        }
        return result
    }

    let build = WeightedGraph<String, Int> {
        ("Core", "UI", 1)
        ("UI", "App", 1)
        ("Core", "App", 1)
    }
    if let dag = build.acyclicView() {
        let direct = dag.filterVertices { $0 != "UI" }
        print(depths(dag)["App"]!)  // 2
        print(depths(direct)["App"]!)  // 1
        print(depths(dag.reversed())["Core"]!)  // 2
        // snippet.hide
        precondition(depths(dag) == ["Core": 0, "UI": 1, "App": 2])
        precondition(depths(direct) == ["Core": 0, "App": 1])
        precondition(depths(dag.reversed()) == ["App": 0, "UI": 1, "Core": 2])
        // snippet.show
    }
    // snippet.hide
    else {
        preconditionFailure("Expected an acyclic build graph")
    }
#endif
