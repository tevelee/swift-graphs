import Graphs

/// An observer can name an algorithm's events before and after its strategy took over that name.
func strategyEvents() {
    typealias Roads = WeightedGraph<Int, UInt>
    let roads = Roads {
        (0, 1, 2)
        (1, 2, 2)
        (0, 2, 9)
        (2, 0, 1)
    }

    func check(_ query: (_ matched: @escaping () -> Void) -> Void) {
        var matches = 0
        query { matches += 1 }
        precondition(matches > 0)
    }

    #if !CORE
        check { matched in
            _ = roads.connectedComponents(using: .dfs().observing(DFSConnectedComponents<Roads>.EventCases.componentFinished) { _ in matched() })
        }
        check { matched in
            let selector = UnionFindConnectedComponents<Roads>.EventCases.componentFinished
            _ = roads.connectedComponents(using: .unionFind().observing(selector) { _ in matched() })
        }
        check { matched in
            _ = roads.stronglyConnectedComponents(using: .tarjan().observing(Tarjan<Roads>.EventCases.componentFinished) { _ in matched() })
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
            _ = roads.centrality(using: .pageRank().observing(PageRankCentrality<Roads>.EventCases.iterationFinished) { _ in matched() })
        }
        check { matched in
            _ = roads.detectCommunities(using: .louvain().observing(LouvainCommunityDetection<Roads>.EventCases.vertexMoved) { _ in matched() })
        }
        check { matched in
            _ = roads.findCliques(using: .bronKerbosch().observing(BronKerboschCliqueDetection<Roads>.EventCases.cliqueFound) { _ in matched() })
        }
        check { matched in _ = roads.colorGraph(using: .greedy().observing(.vertexExamined) { _ in matched() }) }
        check { matched in _ = roads.colorGraph(using: .dsatur().observing(.vertexExamined) { _ in matched() }) }
    #endif
    print("Verified \(#function)")
}
