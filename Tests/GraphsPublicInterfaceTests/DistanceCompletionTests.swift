import Graphs
import Testing

struct DistanceCompletionTests {
    @Test func distanceMapsReturnCompletionAndKeepSettledLabels() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        var seen: [Int] = []
        let bfs = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().stoppingAfterExpanding(2)
        var row = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        let complete = graph.shortestDistances(from: 0, storingIn: &row, using: bfs.observing(.vertexExamined) { seen.append($0) })
        #expect(!complete)
        #expect(seen == [0, 1])
        #expect([row[0], row[1], row[2]] == [0, 1, nil])

        var projected = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        let finished = graph.shortestDistances(from: 0, storingIn: &projected, using: bfs.distancesOnly())
        #expect(!finished)
        #expect(projected[1] == 1)
        var exact = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        let exhausted = graph.shortestDistances(from: 1, storingIn: &exact, using: bfs)
        #expect(exhausted)
        #expect(exact[2] == 1)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func interruptedBucketSearchDropsTentativeCosts() async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1), (1, 2)])
                _ = try? graph.withTaskCancellation { view in
                    var distances = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
                    let complete = view.shortestDistances(
                        from: 0,
                        storingIn: &distances,
                        using: .zeroOneBFS(weight: .uniform(1)).observing(.edgeRelaxed) { _ in
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    )
                    #expect(!complete)
                    #expect(distances[0] == 0)
                    #expect(distances[1] == nil)
                }
                #expect(Task.isCancelled)
            }.value
        }

        @Test func negativeCycleInvalidatesDistanceMaps() {
            let graph = InlineGraph(edges: [(0, 0)])
            var distances = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
            let valid = graph.shortestDistances(from: 0, storingIn: &distances, using: .bellmanFord(weight: .uniform(-1)))
            #expect(!valid)
            #expect(distances[0] == nil)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func aBudgetCanLeaveAnEmptyRankingIncomplete() {
            let empty = InlineGraph<Int, SimpleEdge<Int>>()
            let chain = InlineGraph(edges: [(0, 1), (1, 2)])
            let search = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().stoppingAfterExpanding(1)
            let complete = empty.centrality(using: .harmonic(using: search))
            let interrupted = chain.centrality(using: .harmonic(using: search))
            #expect(complete.isComplete && complete.values.isEmpty)
            #expect(!interrupted.isComplete)
            #expect(interrupted.values.isEmpty && interrupted.normalizedValues.isEmpty)
            #expect(interrupted.mostCentralVertex() == nil)
            #expect(interrupted.verticesByCentrality().isEmpty)
        }

        @Test func cancellationDiscardsCompletedCentralityScores() async {
            await Task {
                let graph = InlineGraph(edges: [(0, 0), (1, 2)])
                _ = try? graph.withTaskCancellation { view in
                    let scores = view.centrality(
                        using: .harmonic(using: .bfs()).observing(.vertexExamined) { vertex in
                            if vertex == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    )
                    #expect(scores.values.isEmpty)
                }
                #expect(Task.isCancelled)
            }.value
        }

        @Test func emptyAndDisconnectedGraphsHaveCompleteEccentricities() {
            let empty = InlineGraph<Int, SimpleEdge<Int>>().distanceMetrics.eccentricities(using: .bfs())
            #expect(empty.isComplete)
            #expect(empty.values.isEmpty)
            #expect(empty.radius == nil)
            #expect(empty.diameter == nil)

            let disconnected = InlineGraph(edges: [(0, 1)]).distanceMetrics.eccentricities(using: .bfs())
            #expect(disconnected.isComplete)
            #expect(disconnected.radius == .finite(1))
            #expect(disconnected.diameter == .infinite)
        }

        @Test func interruptedRowsInvalidateGlobalMetricsIncludingEarlierScores() {
            let graph = InlineGraph(edges: [(0, 0), (1, 2), (2, 3)])
            let bfs = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().stoppingAfterExpanding(1)
            #expect(graph.distanceMetrics.eccentricity(of: 0, using: bfs) == .infinite)
            #expect(graph.distanceMetrics.eccentricity(of: 1, using: bfs) == nil)
            let interrupted = graph.distanceMetrics.eccentricities(using: bfs)
            #expect(!interrupted.isComplete)
            #expect(interrupted.values.isEmpty)
            #expect(interrupted.radius == nil)
            #expect(interrupted.diameter == nil)
            #expect(graph.distanceMetrics.radius(using: bfs) == nil)
            #expect(graph.distanceMetrics.diameter(using: bfs.distancesOnly()) == nil)
            #expect(graph.centrality(using: .closeness(using: bfs)).values.isEmpty)
            #expect(graph.centrality(using: .harmonic(using: bfs.distancesOnly())).values.isEmpty)
            #expect(graph.distanceMetrics.eccentricity(of: 1, using: .bfs().stoppingAfterDiscovering(2)) == nil)
            let complete = graph.distanceMetrics.eccentricities(using: .bfs().stoppingAfterExpanding(3))
            #expect(complete.isComplete)
            #expect(complete.values.count == 4)
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            @Test func aWeightedBudgetCanSufficeDespiteStaleHeapEntries() {
                let graph = WeightedGraph<Int, UInt> {
                    (0, 1, 1)
                    (1, 2, 1)
                    (0, 2, 8)
                }
                let dijkstra = Dijkstra<WeightedGraph<Int, UInt>, UInt>(weight: .value)
                let capped = dijkstra.stoppingAfterExpanding(2).observing(.vertexExamined) { _ in }
                #expect(graph.distanceMetrics.eccentricity(of: 0, using: capped) == nil)
                #expect(graph.distanceMetrics.diameter(using: capped) == nil)
                #expect(graph.distanceMetrics.radius(using: dijkstra.stoppingAfterExpanding(2).skippingSettledDestinations()) == nil)
                #expect(graph.distanceMetrics.eccentricity(of: 0, using: dijkstra.stoppingAfterExpanding(3)) == .finite(2))
                #expect(graph.distanceMetrics.radius(using: dijkstra.stoppingAfterExpanding(3).skippingSettledDestinations()) == .finite(2))
            }
        #endif
    #endif
}
