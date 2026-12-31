import Graphs

// A single directed edge joins its endpoints in one weak component and two strong ones.
private struct OneWayComponents: ConnectedComponentsAlgorithm, StronglyConnectedComponentsAlgorithm {
    typealias Graph = WeightedGraph<Int, UInt>
    typealias Event = Never

    func connectedComponents(in graph: Graph, observation: AlgorithmObservation<Never>?) -> ConnectedComponentsResult<Int> {
        .init(components: [Array(graph.vertices())])
    }

    func stronglyConnectedComponents(in graph: Graph, observation: AlgorithmObservation<Never>?) -> StronglyConnectedComponentsResult<Int> {
        .init(components: graph.vertices().map { [$0] })
    }
}

/// An observer can name an algorithm's events before and after its strategy took over that name.
/// Strategies that dropped the `Algorithm` suffix keep their factories.
func strategyEvents() {
    typealias Roads = WeightedGraph<Int, UInt>
    let roads = Roads {
        (0, 1, 2)
        (1, 2, 2)
        (0, 2, 9)
        (2, 0, 1)
    }

    precondition(Roads { (0, 1, 1) }.connectedComponents(using: OneWayComponents()).componentCount == 1)
    precondition(Roads { (0, 1, 1) }.stronglyConnectedComponents(using: OneWayComponents()).componentCount == 2)

    func check(_ query: (_ matched: @escaping () -> Void) -> Void) {
        var matches = 0
        query { matches += 1 }
        precondition(matches > 0)
    }

    #if !CORE
        #if !RELEASED_0_12_0 && !RELEASED_0_13_0
            let jobs = Roads { (0, 1, 1) }
            #if RELEASED_0_14_0
                let batches = jobs.readyGenerations()
            #else
                let batches = jobs.lazy.topologicalGenerations()
            #endif
            precondition(Array(batches) == [[0], [1]])
            var labels = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
            #if RELEASED_0_14_0
                precondition(roads.labelWeaklyConnectedComponents(storingIn: &labels) == 1)
                precondition(Array(roads.weakComponentSequence()).count == 1)
                precondition(Array(roads.strongComponentSequence()).count == 1)
            #else
                precondition(roads.connectedComponents(storingIn: &labels) == 1)
                precondition(Array(roads.lazy.connectedComponents()).count == 1)
                precondition(Array(roads.lazy.stronglyConnectedComponents()).count == 1)
            #endif
            precondition(labels[0] == 0 && labels[1] == 0 && labels[2] == 0)
        #endif
        check { matched in
            _ = roads.connectedComponents(using: .dfs().observing(DepthFirstConnectedComponents<Roads>.EventCases.componentFinished) { _ in matched() })
        }
        check { matched in
            let selector = UnionFindConnectedComponents<Roads>.EventCases.componentFinished
            _ = roads.connectedComponents(using: .unionFind().observing(selector) { _ in matched() })
        }
        check { matched in
            _ = roads.stronglyConnectedComponents(
                using: .tarjan().observing(TarjanStronglyConnectedComponents<Roads>.EventCases.componentFinished) { _ in matched() }
            )
        }
        check { matched in
            _ = roads.stronglyConnectedComponents(using: .kosaraju().observing(Kosaraju<Roads>.EventCases.componentFinished) { _ in matched() })
        }
        check { matched in
            _ = roads.articulationPoints(using: .tarjan().observing(TarjanArticulationPoints<Roads>.EventCases.vertexDiscovered) { _ in matched() })
        }
        check { matched in
            let selector = BellmanFord<Roads, UInt>.EventCases.edgeRelaxed
            _ = roads.shortestPath(from: 0, to: 2, using: .bellmanFord(weight: .value).observing(selector) { _ in matched() })
        }
        check { matched in
            let selector = SPFA<Roads, UInt>.EventCases.edgeRelaxed
            _ = roads.shortestPath(from: 0, to: 2, using: .spfa(weight: .value).observing(selector) { _ in matched() })
        }
        check { matched in
            let selector = BidirectionalDijkstra<Roads, UInt>.EventCases.meetingFound
            _ = roads.shortestPath(from: 0, to: 2, using: .bidirectionalDijkstra(weight: .value).observing(selector) { _ in matched() })
        }
        check { matched in
            let selector = BacktrackingDijkstra<Roads, UInt>.EventCases.vertexExamined
            _ = roads.allShortestPaths(from: 0, to: 2, using: .backtrackingDijkstra(weight: .value).observing(selector) { _ in matched() })
        }
        check { matched in
            let selector = FloydWarshall<Roads, UInt>.EventCases.vertexExamined
            _ = roads.shortestPathsForAllPairs(using: .floydWarshall(weight: .value).observing(selector) { _ in matched() })
        }

        // A handler can also spell out the event and its payload.
        var improvements: [BellmanFord<Roads, UInt>.Relaxation] = []
        func record(_ event: BellmanFord<Roads, UInt>.Event) {
            if case .edgeRelaxed(let relaxation) = event { improvements.append(relaxation) }
        }
        _ = roads.shortestPath(from: 0, to: 2, using: .bellmanFord(weight: .value).observing { record($0) })
        precondition(improvements.last?.newCost == 4)
    #endif

    #if FULL
        check { matched in
            _ = roads.satisfiesDirac(using: .standard().observing(DiracProperty<Roads>.EventCases.minimumDegreeComputed) { _ in matched() })
        }
        check { matched in
            _ = roads.satisfiesOre(using: .standard().observing(OreProperty<Roads>.EventCases.vertexPairChecked) { _ in matched() })
        }
        check { matched in
            _ = roads.centrality(using: .degree().observing(DegreeCentrality<Roads>.EventCases.degreeComputed) { _ in matched() })
        }
        check { matched in
            _ = roads.centrality(using: .closeness().observing(ClosenessCentrality<Roads>.EventCases.vertexExamined) { _ in matched() })
        }
        check { matched in
            _ = roads.centrality(using: .betweenness().observing(BetweennessCentrality<Roads>.EventCases.vertexExamined) { _ in matched() })
        }
        check { matched in
            _ = roads.centrality(using: .eigenvector().observing(EigenvectorCentrality<Roads>.EventCases.iterationFinished) { _ in matched() })
        }
        check { matched in
            _ = roads.centrality(using: .pageRank().observing(PageRank<Roads>.EventCases.iterationFinished) { _ in matched() })
        }
        check { matched in
            _ = roads.communities(using: .louvain().observing(Louvain<Roads>.EventCases.vertexMoved) { _ in matched() })
        }
        check { matched in
            _ = roads.cliques(using: .bronKerbosch().observing(BronKerbosch<Roads>.EventCases.cliqueFound) { _ in matched() })
        }
        check { matched in _ = roads.coloring(using: .greedy().observing(.vertexExamined) { _ in matched() }) }
        check { matched in _ = roads.coloring(using: .dsatur().observing(.vertexExamined) { _ in matched() }) }
    #endif

    // These strategies were renamed together with their events, so only the factories reach both.
    precondition(roads.isCyclic(using: .dfs()) && roads.isCyclic(using: .unionFind()))
    func count<A: TreePropertyAlgorithm>(_ graph: A.Graph, using strategy: A) -> Int where A.Graph: EdgeListGraph {
        graph.edgeCount
    }
    precondition(count(roads, using: .bfs()) == 4)
    precondition(!roads.isTree() && !roads.isTree(using: .dfs()) && !roads.isTree(using: .singlePass()))
    check { matched in
        let strategy = CompositeTreeProperty<Roads>.bfs().observing(CompositeTreeProperty<Roads>.EventCases.edgeCountChecked) { pair in
            if pair.expected == 2 && pair.actual == 4 { matched() }
        }
        _ = roads.isTree(using: strategy)
    }
    check { matched in _ = roads.isConnected(using: .bfs().observing { _ in matched() }) }
    check { matched in _ = roads.isBipartite(using: .bfs().observing { _ in matched() }) }
    check { matched in _ = roads.isBipartite(using: .dfs().observing { _ in matched() }) }
    #if !CORE
        precondition(roads.isPlanar(using: .eulerFormula()) && roads.isPlanar(using: .leftRight()))
        precondition(roads.shortestDistance(from: 0, to: 2, using: .uniformCostSearch(weight: .value)) == 4)
        precondition(Array(roads.allPaths(from: 0, to: 2, using: .dfs(maxLength: 1))).count == 1)
    #endif
    #if FULL
        precondition(roads.coloring(using: .greedy()).colorCount == 3)
        precondition(roads.coloring(using: .dsatur()).colorCount == 3)
        precondition(roads.coloring(using: .welshPowell()).colorCount == 3)
        precondition(roads.coloring(using: .sequential(orderUsing: .smallestLastVertex())).colorCount == 3)
        precondition(roads.coloring(using: .sequential(orderUsing: .reverseCuthillMcKee())).colorCount == 3)
        check { matched in _ = roads.coloring(using: .greedy().observing(.vertexExamined) { _ in matched() }) }
        check { matched in _ = roads.coloring(using: .dsatur().observing(.vertexExamined) { _ in matched() }) }
    #endif
    print("Verified \(#function)")
}
