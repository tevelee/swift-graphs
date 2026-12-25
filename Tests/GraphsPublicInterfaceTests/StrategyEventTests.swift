import Graphs
import Testing

/// One type names an algorithm: it runs as a strategy and owns its events.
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

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        @Test func hamiltonianConditions() {
            let dirac = count(DiracProperty<Roads>.EventCases.minimumDegreeComputed, of: DiracProperty()) { _ = roads.satisfiesDirac(using: $0) }
            let ore = count(OreProperty<Roads>.EventCases.vertexPairChecked, of: OreProperty()) { _ = roads.satisfiesOre(using: $0) }
            #expect(dirac == 1)
            #expect(ore > 0)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func components() {
            let dfs = count(DepthFirstConnectedComponents<Roads>.EventCases.componentFinished, of: DepthFirstConnectedComponents()) {
                _ = roads.connectedComponents(using: $0)
            }
            let unionFind = count(UnionFindConnectedComponents<Roads>.EventCases.componentFinished, of: UnionFindConnectedComponents()) {
                _ = roads.connectedComponents(using: $0)
            }
            let tarjan = count(TarjanStronglyConnectedComponents<Roads>.EventCases.componentFinished, of: TarjanStronglyConnectedComponents()) {
                _ = roads.stronglyConnectedComponents(using: $0)
            }
            let kosaraju = count(Kosaraju<Roads>.EventCases.componentFinished, of: Kosaraju()) { _ = roads.stronglyConnectedComponents(using: $0) }
            let cuts = count(TarjanArticulationPoints<Roads>.EventCases.vertexDiscovered, of: TarjanArticulationPoints()) {
                _ = roads.articulationPoints(using: $0)
            }
            #expect([dfs, unionFind, tarjan, kosaraju] == [1, 1, 1, 1])
            #expect(cuts == 3)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func shortestPaths() {
            let bellmanFord = count(BellmanFord<Roads, UInt>.EventCases.edgeRelaxed, of: BellmanFord(weight: .value)) {
                _ = roads.shortestPath(from: 0, to: 2, using: $0)
            }
            let spfa = count(SPFA<Roads, UInt>.EventCases.edgeRelaxed, of: SPFA(weight: .value)) {
                _ = roads.shortestPath(from: 0, to: 2, using: $0)
            }
            let bidirectional = count(BidirectionalDijkstra<Roads, UInt>.EventCases.meetingFound, of: BidirectionalDijkstra(weight: .value)) {
                _ = roads.shortestPath(from: 0, to: 2, using: $0)
            }
            let ties = count(BacktrackingDijkstra<Roads, UInt>.EventCases.vertexExamined, of: BacktrackingDijkstra(weight: .value)) {
                _ = roads.allShortestPaths(from: 0, to: 2, using: $0)
            }
            let table = count(FloydWarshall<Roads, UInt>.EventCases.vertexExamined, of: FloydWarshall(weight: .value)) {
                _ = roads.shortestPathsForAllPairs(using: $0)
            }
            #expect([bellmanFord, spfa, bidirectional, ties, table].allSatisfy { $0 > 0 })
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func centralityAndCommunities() {
            let degree = count(DegreeCentrality<Roads>.EventCases.degreeComputed, of: DegreeCentrality()) { _ = roads.centrality(using: $0) }
            let closeness = count(ClosenessCentrality<Roads>.EventCases.vertexExamined, of: ClosenessCentrality()) { _ = roads.centrality(using: $0) }
            let betweenness = count(BetweennessCentrality<Roads>.EventCases.vertexExamined, of: BetweennessCentrality()) {
                _ = roads.centrality(using: $0)
            }
            let eigenvector = count(EigenvectorCentrality<Roads>.EventCases.iterationFinished, of: EigenvectorCentrality()) {
                _ = roads.centrality(using: $0)
            }
            let pageRank = count(PageRank<Roads>.EventCases.iterationFinished, of: PageRank()) { _ = roads.centrality(using: $0) }
            let louvain = count(Louvain<Roads>.EventCases.vertexMoved, of: Louvain()) {
                _ = roads.detectCommunities(using: $0)
            }
            #expect([degree, closeness, betweenness] == [3, 3, 3])
            #expect([eigenvector, pageRank, louvain].allSatisfy { $0 > 0 })
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        @Test func cliques() {
            let found = count(BronKerbosch<Roads>.EventCases.cliqueFound, of: BronKerbosch()) {
                _ = roads.findCliques(using: $0)
            }
            #expect(found == 1)
        }
    #endif
}
