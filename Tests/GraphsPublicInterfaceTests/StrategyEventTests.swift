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
            let dirac = count(DiracProperty<Roads>.EventCases.minimumDegreeComputed, of: DiracProperty()) { _ = roads.hamiltonian.satisfiesDirac(using: $0) }
            let ore = count(OreProperty<Roads>.EventCases.vertexPairChecked, of: OreProperty()) { _ = roads.hamiltonian.satisfiesOre(using: $0) }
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
                _ = roads.communities(using: $0)
            }
            #expect([degree, closeness, betweenness] == [3, 3, 3])
            #expect([eigenvector, pageRank, louvain].allSatisfy { $0 > 0 })
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        @Test func cliques() {
            let found = count(BronKerbosch<Roads>.EventCases.cliqueFound, of: BronKerbosch()) {
                _ = roads.cliques(using: $0)
            }
            #expect(found == 1)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func dagEdges() {
            let graph = Roads(edges: [(0, 1, 2), (1, 2, 3)])
            var costs: [UInt] = []
            let selector = DAGPaths<Roads, UInt>.EventCases.edgeExamined
            _ = graph.longestPath(from: 0, to: 2, using: .dag(weight: .value).observing(selector) { costs.append(graph[$0]) })
            #expect(costs == [2, 3])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func boundedDistances() {
            typealias Network = WeightedGraph<Int, Int>
            typealias Cases = Dial<Network>.EventCases
            let graph = Network(edges: [(0, 1, 1), (0, 1, 0)])
            for strategy: Dial<Network> in [.dial(maximumEdgeWeight: 1), .zeroOneBFS()] {
                var settled: [Int] = []
                var improved: [Int] = []
                _ = graph.shortestDistances(
                    from: 0,
                    using:
                        strategy
                        .observing(Cases.vertexExamined) { settled.append($0) }
                        .observing(Cases.edgeRelaxed) { improved.append($0.newCost) }
                )
                #expect(settled == [0, 1])
                #expect(improved == [1, 0])
            }
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
        @Test func settledTimes() {
            let selector = TimeDependentDijkstra<Roads, UInt>.EventCases.settled
            var stops: [Int] = []
            var times: [UInt] = []
            let trip = roads.earliestArrival(
                from: 0,
                to: 2,
                using: .timeDependentDijkstra(departingAt: UInt(10), arrival: { edge, time in time + roads[edge] })
                    .observing(selector) { arrival in
                        stops.append(arrival.vertex)
                        times.append(arrival.time)
                    }
            )
            #expect(stops == [0, 1, 2])
            #expect(times == [10, 12, 14])
            #expect(trip?.time == times.last)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func blossomProgress() {
            typealias Network = InlineGraph<Int?, SimpleEdge<Int?>>
            typealias Cases = EdmondsBlossom<Network>.EventCases
            let graph = Network(vertices: [0, 1, nil], edges: [(0, 1), (1, nil), (nil, 0)])
            var examined: [Int?] = []
            var bases: [Int?] = []
            var sizes: [Int] = []
            _ = graph.maximumMatching(
                using: .blossom()
                    .observing(Cases.vertexExamined) { examined.append($0) }
                    .observing(Cases.blossomContracted) { bases.append($0) }
                    .observing(Cases.matchingAugmented) { sizes.append($0) }
            )
            #expect(examined.contains(nil))
            #expect(bases == [nil])
            #expect(sizes == [1])
        }
    #endif
}
