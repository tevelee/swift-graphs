import Graphs
import PropertyBased
import Testing

#if !GRAPHS_USES_TRAITS || (GRAPHS_ANALYSIS && GRAPHS_CONNECTIVITY && GRAPHS_OPTIMIZATION && GRAPHS_PATHFINDING && GRAPHS_PLANARITY)
    /// The same call on the same graph gives the same result, whatever memory the process has allocated in
    /// between. Swift seeds the iteration order of each set and dictionary from its storage, so a result
    /// that follows that order changes from call to call.
    @Suite(.replaySeed)
    struct DeterminismProperties {
        @Test func repeatedCallsGiveTheSameResult() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 10), GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                let built = Built(spec)
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                for (call, answer) in determinismAnswers(built, source: built.vertices[s], target: built.vertices[t]) {
                    var results = [answer()]
                    var ballast: [Set<Int>] = []
                    for round in 1 ... 3 {
                        ballast.append(Set(0 ..< round * 5 + spec.arcs.count))
                        results.append(answer())
                    }
                    guard let differing = results.first(where: { $0 != results[0] }) else { continue }
                    let counterexample = Counterexample(
                        summary: "Two calls of graph.\(call) on the same graph disagree",
                        call: "graph.\(call)",
                        spec: spec,
                        expected: results[0],
                        actual: differing,
                        steps: ["let source = v[\(s)]", "let target = v[\(t)]"]
                    )
                    // A disagreement can depend on where storage lands, so the replay that reports the shrunk
                    // input may pass. Printing the report here keeps the call and the input in the log.
                    print(counterexample.report)
                    verify(false, else: counterexample)
                    _ = ballast
                }
            }
        }
    }

    /// Ordered results of algorithms, with vertices and edges named by spec index.
    func determinismAnswers(_ built: Built, source: Built.Vertex, target: Built.Vertex) -> [(String, () -> String)] {
        let graph = built.graph
        let undirected = graph.undirected()
        let costs = undirected.costFromBase(built.weight)
        func perVertex<Value>(_ values: [Built.Vertex: Value]) -> String {
            "\(built.vertices.map { values[$0].map { "\($0)" } ?? "-" })"
        }
        func vertexLists(_ lists: [[Built.Vertex]]) -> String { "\(lists.map { $0.map(built.id) })" }
        var answers: [(String, () -> String)] = [
            ("coloring(using: .greedy()).vertexColors", { perVertex(graph.coloring(using: .greedy()).vertexColors) }),
            ("coloring(using: .dsatur()).vertexColors", { perVertex(graph.coloring(using: .dsatur()).vertexColors) }),
            ("coloring(using: .welshPowell()).vertexColors", { perVertex(graph.coloring(using: .welshPowell()).vertexColors) }),
            (
                "coloring(using: .sequential(orderUsing: .smallestLastVertex())).vertexColors",
                { perVertex(graph.coloring(using: .sequential(orderUsing: .smallestLastVertex())).vertexColors) }
            ),
            ("vertexOrder(using: .smallestLastVertex())", { "\(graph.vertexOrder(using: .smallestLastVertex()).orderedVertices.map(built.id))" }),
            ("vertexOrder(using: .reverseCuthillMcKee())", { "\(graph.vertexOrder(using: .reverseCuthillMcKee()).orderedVertices.map(built.id))" }),
            ("topologicalSort(using: .kahn()).sortedVertices", { "\(graph.topologicalSort(using: .kahn()).sortedVertices.map(built.id))" }),
            ("topologicalSort(using: .dfs()).sortedVertices", { "\(graph.topologicalSort(using: .dfs()).sortedVertices.map(built.id))" }),
            ("components.strong(using: .tarjan()).components", { vertexLists(graph.stronglyConnectedComponents(using: .tarjan()).components) }),
            ("components.strong(using: .kosaraju()).components", { vertexLists(graph.stronglyConnectedComponents(using: .kosaraju()).components) }),
            ("components.weak(using: .dfs()).components", { vertexLists(graph.connectedComponents(using: .dfs()).components) }),
            ("components.weak(using: .unionFind()).components", { vertexLists(graph.connectedComponents(using: .unionFind()).components) }),
            ("undirected().articulationPoints().bridges", { "\(undirected.articulationPoints().bridges.map { built.id($0.base) })" }),
            ("undirected().communities().communities", { vertexLists(undirected.communities().communities) }),
            ("centrality(using: .closeness()).values", { perVertex(graph.centrality(using: .closeness()).values) }),
            ("centrality(using: .betweenness(normalized: false)).values", { perVertex(graph.centrality(using: .betweenness(normalized: false)).values) }),
            ("centrality(using: .pageRank()).values", { perVertex(graph.centrality(using: .pageRank()).values) }),
            ("centrality(using: .eigenvector()).values", { perVertex(graph.centrality(using: .eigenvector()).values) }),
            ("centrality(using: .degree()).values", { perVertex(graph.centrality(using: .degree()).values) }),
            (
                "undirected().minimumSpanningForest(using: .kruskal(weight: costs)).edges()",
                { "\(undirected.minimumSpanningForest(using: .kruskal(weight: costs)).edges().map { built.id($0.base) })" }
            ),
            (
                "undirected().minimumSpanningForest(using: .prim(weight: costs)).edges()",
                { "\(undirected.minimumSpanningForest(using: .prim(weight: costs)).edges().map { built.id($0.base) })" }
            ),
            (
                "undirected().minimumSpanningForest(using: .boruvka(weight: costs)).edges()",
                { "\(undirected.minimumSpanningForest(using: .boruvka(weight: costs)).edges().map { built.id($0.base) })" }
            ),
            (
                "undirected().minimumCut(using: .stoerWagner(weight: costs))",
                {
                    guard let cut = undirected.minimumCut(using: .stoerWagner(weight: costs)) else { return "nil" }
                    return "\(cut.partitionA.map(built.id).sorted()) \(cut.cutEdges.map { built.id($0.base) })"
                }
            ),
            (
                "shortestPath(from: source, to: target, using: .dijkstra(weight: .nonnegative(weight)))?.edges",
                { "\(graph.shortestPath(from: source, to: target, using: .dijkstra(weight: .nonnegative(built.weight)))?.edges.map(built.id) ?? [])" }
            ),
            (
                "shortestPath(from: source, to: target, using: .bidirectionalDijkstra(weight: .nonnegative(weight)))?.edges",
                {
                    let path = graph.shortestPath(from: source, to: target, using: .bidirectionalDijkstra(weight: .nonnegative(built.weight)))
                    return "\(path?.edges.map(built.id) ?? [])"
                }
            ),
            (
                "kShortestPaths(from: source, to: target, k: 4, using: .yen(weight: .nonnegative(weight)))",
                { "\(graph.kShortestPaths(from: source, to: target, k: 4, using: .yen(weight: .nonnegative(built.weight))).map { $0.edges.map(built.id) })" }
            ),
            (
                "allPaths(from: source, to: target, maxLength: 4)",
                { "\(Array(graph.allPaths(from: source, to: target, maxLength: 4)).map { $0.edges.map(built.id) })" }
            ),
            (
                "flow(from: source, to: target).maximum(using: .dinic(capacity: capacity))",
                {
                    let flow = graph.maximumFlow(from: source, to: target, using: .dinic(capacity: built.capacity))
                    return "\(built.edges.map(flow.flow(through:)))"
                }
            ),
        ]
        answers.append(
            (
                "undirected().planarEmbedding()",
                {
                    guard case .planar(let embedding) = undirected.planarEmbedding() else { return "non-planar" }
                    return perVertex(embedding.rotationSystem.mapValues { $0.map(built.id) })
                }
            )
        )
        #if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
            answers.append(("cliques().cliques", { vertexLists(graph.cliques().cliques) }))
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
            answers.append(contentsOf: [
                ("eulerian.path()?.edges", { "\(graph.eulerianPath()?.edges.map(built.id) ?? [])" }),
                ("hamiltonianPath(using: .backtracking())?.vertices", { "\(graph.hamiltonianPath(using: .backtracking())?.vertices.map(built.id) ?? [])" }),
                ("hamiltonianCycle(using: .backtracking())?.vertices", { "\(graph.hamiltonianCycle(using: .backtracking())?.vertices.map(built.id) ?? [])" }),
            ])
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
            answers.append(("findIsomorphism(to: graph)", { perVertex(graph.findIsomorphism(to: graph)?.mapValues(built.id) ?? [:]) }))
        #endif
        return answers
    }
#endif
