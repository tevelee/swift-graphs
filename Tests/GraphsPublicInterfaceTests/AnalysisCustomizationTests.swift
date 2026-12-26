import Graphs
import Testing

struct AnalysisCustomizationTests {

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func linkStrengthAndRestartWeightsAreIndependent() throws {
            let graph = InlineGraph(edges: [(0, 1), (0, 2)])
            let weights = DictionaryPropertyMap([0: 1.0], defaultValue: 0.0)
            let strength = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, Double>.edge {
                $0.destination == 1 ? Double.greatestFiniteMagnitude : Double.greatestFiniteMagnitude / 3
            }
            let result = try graph.centrality(
                using: .pageRank(dampingFactor: 1, maxIterations: 1)
                    .weighted(by: strength).converging(to: 0).personalized(by: weights)
            )
            #expect(abs(result.values[1, default: 0] - 0.75) < 1e-12)
            #expect(abs(result.values[2, default: 0] - 0.25) < 1e-12)
            let dangling = try graph.centrality(using: .pageRank().personalized(by: weights).weighted(by: .edge { _ in 0 }))
            #expect(dangling.values[0] == 1)
        }

        @Test func incomingStrengthAndPassOrder() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: a, to: c)
            let scores = graph.centrality(
                using: .eigenvector(maxIterations: 1)
                    .weighted(by: .edge { graph.destination(of: $0) == b ? 2 : 1 }).converging(to: 0)
            )
            #expect(scores.values == [a: 0, b: 1, c: 0.75])
            var events = 0
            let result = graph.communities(
                using: .louvain()
                    .ordered(using: .largestDegreeFirst().observing { _ in events += 1 })
                    .weighted(by: .edge { _ in 0 }).withResolution(0.5)
            )
            #expect(events > 0 && result.communities == [[a], [b], [c]])
            #expect(result.modularity == 0)
        }

        @Test func directedModularityUsesStrengths() {
            let graph = InlineGraph(edges: [(0, 0), (1, 1)])
            let result = graph.communities(
                using: .louvain()
                    .weighted(by: .edge { $0.source == 0 ? 1 : 3 }).withResolution(0.5)
            )
            #expect(abs(result.modularity - 0.6875) < 1e-12)
            let unit = graph.communities(using: .louvain().weighted(by: .edge { _ in 1 }))
            #expect(unit == graph.communities(using: .louvain()))
        }

        @Test func parallelRoutesAndIncompleteRows() {
            let graph = InlineGraph(edges: [(0, 1), (0, 1), (0, 2), (1, 3), (2, 3)])
            var events = 0
            let result = graph.centrality(using: .betweenness(using: .bfs().recordingAllPredecessors().observing { _ in events += 1 }).unnormalized())
            #expect(result.values[1] == 2.0 / 3.0 && result.values[2] == 1.0 / 3.0)
            #expect(events > 0 && result.values == graph.centrality(using: .betweenness().unnormalized()).values)
            let partial = graph.centrality(using: .betweenness(using: .bfs().stoppingAfterExpanding(0).recordingAllPredecessors()))
            #expect(!partial.isComplete)
            #expect(partial.values.isEmpty)
        }

        @Test func predecessorScoresStayIndependentAcrossSourcesAndComponents() {
            var graph = AdjacencyList()
            let vertices = (0 ..< 9).map { _ in graph.addVertex() }
            graph.remove(vertex: vertices[2])
            // Both starts reach the diamond. Only the first has two routes through its left branch.
            for (start, end) in [(0, 1), (0, 1), (0, 3), (4, 1), (4, 3), (1, 5), (3, 5), (6, 7)] {
                graph.addEdge(from: vertices[start], to: vertices[end])
            }

            let result = graph.centrality(using: .betweenness(using: .bfs().recordingAllPredecessors()).unnormalized())
            #expect(result.values.count == graph.vertexCount)
            #expect(result.values[vertices[1]] == 2.0 / 3.0 + 0.5)
            #expect(result.values[vertices[3]] == 1.0 / 3.0 + 0.5)
            for i in [0, 4, 5, 6, 7, 8] { #expect(result.values[vertices[i]] == 0) }
        }

        @Test(arguments: [1, 2])
        func smallGraphsStillRequireCompletePredecessorSearches(_ count: Int) {
            let graph = LazyIncidenceGraph { (_: Int) -> [Int] in [] }.withVertices(0 ..< count)
            var discoveries: [Int] = []
            let scores = graph.centrality(
                using: .betweenness(using: .bfs().recordingAllPredecessors().observing(.vertexDiscovered) { discoveries.append($0) })
            )
            #expect(discoveries == Array(0 ..< count))
            #expect(scores.values == Dictionary(uniqueKeysWithValues: (0 ..< count).map { ($0, 0.0) }))

            let partial = graph.centrality(using: .betweenness(using: .bfs().stoppingAfterExpanding(0).recordingAllPredecessors()))
            #expect(!partial.isComplete)
            #expect(partial.values.isEmpty)
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            @Test func aZeroCostEdgeInvalidatesBetweennessEvenWithoutAnIntermediateVertex() {
                let graph = WeightedGraph<Int, UInt> { (0, 1, 0) }
                let scores = graph.centrality(using: .betweenness(using: .dijkstra(weight: .value).recordingAllPredecessors()).unnormalized())
                #expect(scores.values.isEmpty)
            }

            @Test func weightedBetweennessRequiresIncreasingDistances() {
                let graph = WeightedGraph<Int, UInt> {
                    (0, 1, 1)
                    (1, 2, 1)
                    (0, 2, 2)
                }
                let scores = graph.centrality(using: .betweenness(using: .dijkstra(weight: .value).recordingAllPredecessors()).unnormalized())
                #expect(scores.values[1] == 0.5)
                let cycle = WeightedGraph<Int, UInt> {
                    (0, 1, 1)
                    (1, 2, 0)
                    (2, 1, 0)
                }
                let invalid = cycle.centrality(using: .betweenness(using: .dijkstra(weight: .value).recordingAllPredecessors()))
                #expect(invalid.values.isEmpty)
            }
        #endif
    #endif
}
