import Graphs

/// Clients written for a release with separate event types name them here. Each name must still match its strategy.
func strategyEvents() {
    typealias Roads = WeightedGraph<Int, UInt>
    let roads = Roads {
        (0, 1, 2)
        (1, 2, 2)
        (0, 2, 9)
        (2, 0, 1)
    }

    func check<S: AlgorithmObserving, Value>(
        _ selector: AlgorithmEventCase<S.Event, Value>,
        of strategy: S,
        run: (ObservedAlgorithm<S>) -> Void
    ) {
        var matches = 0
        run(strategy.observing(selector) { _ in matches += 1 })
        precondition(matches > 0)
    }

    check(DiracProperty<Roads>.EventCases.minimumDegreeComputed, of: .init()) { (strategy: ObservedAlgorithm<StandardDiracPropertyAlgorithm<Roads>>) in
        _ = roads.satisfiesDirac(using: strategy)
    }
    check(OreProperty<Roads>.EventCases.vertexPairChecked, of: .init()) { (strategy: ObservedAlgorithm<StandardOrePropertyAlgorithm<Roads>>) in
        _ = roads.satisfiesOre(using: strategy)
    }

    #if !CORE
        check(DFSConnectedComponents<Roads>.EventCases.componentFinished, of: DFSConnectedComponentsAlgorithm()) {
            _ = roads.connectedComponents(using: $0)
        }
        check(UnionFindConnectedComponents<Roads>.EventCases.componentFinished, of: UnionFindConnectedComponentsAlgorithm()) {
            _ = roads.connectedComponents(using: $0)
        }
        check(Tarjan<Roads>.EventCases.componentFinished, of: TarjanStronglyConnectedComponentsAlgorithm()) {
            _ = roads.stronglyConnectedComponents(using: $0)
        }
        check(Kosaraju<Roads>.EventCases.componentFinished, of: KosarajuStronglyConnectedComponentsAlgorithm()) {
            _ = roads.stronglyConnectedComponents(using: $0)
        }
        check(TarjanArticulationPoints<Roads>.EventCases.vertexDiscovered, of: TarjanArticulationPointsAlgorithm()) {
            _ = roads.articulationPoints(using: $0)
        }
        check(BellmanFord<Roads, UInt>.EventCases.edgeRelaxed, of: BellmanFordShortestPath(weight: .value)) {
            _ = roads.shortestPath(from: 0, to: 2, using: $0)
        }
        check(SPFA<Roads, UInt>.EventCases.edgeRelaxed, of: SPFAShortestPath(weight: .value)) {
            _ = roads.shortestPath(from: 0, to: 2, using: $0)
        }
        check(BidirectionalDijkstra<Roads, UInt>.EventCases.meetingFound, of: BidirectionalDijkstraShortestPath(weight: .value)) {
            _ = roads.shortestPath(from: 0, to: 2, using: $0)
        }
        check(BacktrackingDijkstra<Roads, UInt>.EventCases.vertexExamined, of: BacktrackingDijkstraAllShortestPathsAlgorithm(weight: .value)) {
            _ = roads.allShortestPaths(from: 0, to: 2, using: $0)
        }
        check(FloydWarshall<Roads, UInt>.EventCases.vertexExamined, of: FloydWarshallAllPairs(weight: .value)) {
            _ = roads.shortestPathsForAllPairs(using: $0)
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
        check(DegreeCentrality<Roads>.EventCases.degreeComputed, of: DegreeCentralityAlgorithm()) { _ = roads.centrality(using: $0) }
        check(ClosenessCentrality<Roads>.EventCases.vertexExamined, of: ClosenessCentralityAlgorithm()) { _ = roads.centrality(using: $0) }
        check(BetweennessCentrality<Roads>.EventCases.vertexExamined, of: BetweennessCentralityAlgorithm()) { _ = roads.centrality(using: $0) }
        check(EigenvectorCentrality<Roads>.EventCases.iterationFinished, of: EigenvectorCentralityAlgorithm()) { _ = roads.centrality(using: $0) }
        check(PageRankCentrality<Roads>.EventCases.iterationFinished, of: PageRankCentralityAlgorithm()) { _ = roads.centrality(using: $0) }
        check(LouvainCommunityDetection<Roads>.EventCases.vertexMoved, of: LouvainCommunityDetectionAlgorithm()) {
            _ = roads.detectCommunities(using: $0)
        }
        check(BronKerboschCliqueDetection<Roads>.EventCases.cliqueFound, of: BronKerboschCliqueDetectionAlgorithm()) {
            _ = roads.findCliques(using: $0)
        }
    #endif
    print("Verified \(#function)")
}
