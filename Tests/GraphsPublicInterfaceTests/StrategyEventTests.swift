import Graphs
import Testing

/// A strategy names its own events, so an observer needs no second type.
struct StrategyEventTests {
    private typealias Roads = WeightedGraph<Int, UInt>
    private let roads = Roads {
        (0, 1, 2)
        (1, 2, 2)
        (0, 2, 9)
        (2, 0, 1)
    }

    /// Runs the strategy and returns how many events the selector matched.
    private func count<S: AlgorithmObserving, Value>(
        _ selector: AlgorithmEventCase<S.Event, Value>,
        of strategy: S,
        _ run: (ObservedAlgorithm<S>) -> Void
    ) -> Int {
        var matches = 0
        run(strategy.observing(selector) { _ in matches += 1 })
        return matches
    }

    @Test func hamiltonianConditions() {
        typealias Dirac = StandardDiracPropertyAlgorithm<Roads>
        typealias Ore = StandardOrePropertyAlgorithm<Roads>
        #expect(count(Dirac.EventCases.minimumDegreeComputed, of: Dirac()) { _ = roads.satisfiesDirac(using: $0) } == 1)
        #expect(count(Ore.EventCases.vertexPairChecked, of: Ore()) { _ = roads.satisfiesOre(using: $0) } > 0)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func components() {
            typealias Search = DFSConnectedComponentsAlgorithm<Roads>
            typealias Union = UnionFindConnectedComponentsAlgorithm<Roads>
            typealias Tarjan = TarjanStronglyConnectedComponentsAlgorithm<Roads>
            typealias Kosaraju = KosarajuStronglyConnectedComponentsAlgorithm<Roads>
            typealias Cuts = TarjanArticulationPointsAlgorithm<Roads>
            #expect(count(Search.EventCases.componentFinished, of: Search()) { _ = roads.connectedComponents(using: $0) } == 1)
            #expect(count(Union.EventCases.componentFinished, of: Union()) { _ = roads.connectedComponents(using: $0) } == 1)
            #expect(count(Tarjan.EventCases.componentFinished, of: Tarjan()) { _ = roads.stronglyConnectedComponents(using: $0) } == 1)
            #expect(count(Kosaraju.EventCases.componentFinished, of: Kosaraju()) { _ = roads.stronglyConnectedComponents(using: $0) } == 1)
            #expect(count(Cuts.EventCases.vertexDiscovered, of: Cuts()) { _ = roads.articulationPoints(using: $0) } == 3)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func shortestPaths() {
            typealias BellmanFord = BellmanFordShortestPath<Roads, UInt>
            typealias Queue = SPFAShortestPath<Roads, UInt>
            typealias TwoWay = BidirectionalDijkstraShortestPath<Roads, UInt>
            typealias Ties = BacktrackingDijkstraAllShortestPathsAlgorithm<Roads, UInt>
            typealias Table = FloydWarshallAllPairs<Roads, UInt>
            #expect(count(BellmanFord.EventCases.edgeRelaxed, of: BellmanFord(weight: .value)) { _ = roads.shortestPath(from: 0, to: 2, using: $0) } > 0)
            #expect(count(Queue.EventCases.edgeRelaxed, of: Queue(weight: .value)) { _ = roads.shortestPath(from: 0, to: 2, using: $0) } > 0)
            #expect(count(TwoWay.EventCases.meetingFound, of: TwoWay(weight: .value)) { _ = roads.shortestPath(from: 0, to: 2, using: $0) } > 0)
            #expect(count(Ties.EventCases.vertexExamined, of: Ties(weight: .value)) { _ = roads.allShortestPaths(from: 0, to: 2, using: $0) } > 0)
            #expect(count(Table.EventCases.vertexExamined, of: Table(weight: .value)) { _ = roads.shortestPathsForAllPairs(using: $0) } > 0)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func centralityAndCommunities() {
            typealias Degree = DegreeCentralityAlgorithm<Roads>
            typealias Closeness = ClosenessCentralityAlgorithm<Roads>
            typealias Betweenness = BetweennessCentralityAlgorithm<Roads>
            typealias Eigenvector = EigenvectorCentralityAlgorithm<Roads>
            typealias PageRank = PageRankCentralityAlgorithm<Roads>
            typealias Louvain = LouvainCommunityDetectionAlgorithm<Roads>
            #expect(count(Degree.EventCases.degreeComputed, of: Degree()) { _ = roads.centrality(using: $0) } == 3)
            #expect(count(Closeness.EventCases.vertexExamined, of: Closeness()) { _ = roads.centrality(using: $0) } == 3)
            #expect(count(Betweenness.EventCases.vertexExamined, of: Betweenness()) { _ = roads.centrality(using: $0) } == 3)
            #expect(count(Eigenvector.EventCases.iterationFinished, of: Eigenvector()) { _ = roads.centrality(using: $0) } > 0)
            #expect(count(PageRank.EventCases.iterationFinished, of: PageRank()) { _ = roads.centrality(using: $0) } > 0)
            #expect(count(Louvain.EventCases.vertexMoved, of: Louvain()) { _ = roads.detectCommunities(using: $0) } > 0)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        @Test func cliques() {
            typealias Cliques = BronKerboschCliqueDetectionAlgorithm<Roads>
            #expect(count(Cliques.EventCases.cliqueFound, of: Cliques()) { _ = roads.findCliques(using: $0) } == 1)
        }
    #endif
}
