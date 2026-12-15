import Graphs
import Testing

struct GraphCompositionCustomizationTests {

    @Test func declaredAndObservedPartitions() throws {
        let graph = InlineGraph(edges: [(1, 0), (2, 3)])
        var observed = 0
        let inferred = graph.bipartiteView(using: .dfs().observing { _ in observed += 1 })
        #expect(inferred != nil && observed > 0)
        let sides = try #require(graph.bipartiteView { $0.isMultiple(of: 2) ? .left : .right })
        #expect(Set(sides.leftPartition()) == [0, 2])
        #expect(graph.bipartiteView { _ in .left } == nil)
        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            #expect(sides.maximumMatching(using: .hopcroftKarp()).matchingSize == 2)
        #endif
    }

    @Test func quotientAccumulatesPerOrderedPair() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 0), (3, 0)])
        let groups = VertexPartition(groups: [[0, 1], [2], []])
        let counts = graph.quotient(by: groups, initialEdgeValue: 0) { count, _ in count += 1 }
        #expect(counts.vertexCount == 3 && counts.edgeCount == 2)
        #expect(counts.edges().map { counts[$0] }.sorted() == [1, 2])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func reuseOrdersAndComponentLabels() {
            let graph = InlineGraph(edges: [(0, 2), (1, 2), (2, 3)])
            let order = graph.topologicalSort(using: .kahn().prioritizing(by: <))
            #expect(order.longestPath(in: graph, weight: .uniform(1))?.vertices == [0, 2, 3])
            #expect(order.longestPath(in: graph, weight: .uniform(-1))?.edges.isEmpty == true)
            let cyclic = InlineGraph(edges: [(0, 1), (1, 0), (0, 2), (1, 2)])
            #expect(cyclic.topologicalSort().longestPath(in: cyclic, weight: .uniform(1)) == nil)
            let result = cyclic.stronglyConnectedComponents(using: .tarjan()).condensation(in: cyclic, initialEdgeValue: 0) { count, _ in count += 1 }
            #expect(result.edges().map { result[$0] } == [2])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func pruneTurnsEvenAtDestination() {
            let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4), (0, 5), (5, 4)])
            var inspected = [Int]()
            let paths = graph.allPaths(
                from: 0,
                to: 4,
                using: .dfs(maxLength: 3)
                    .allowingTraversal { $0.to != 5 }
                    .allowingTraversal { step in
                        inspected.append(step.from)
                        return step.previousEdge?.source != 1 || step.to != 4
                    }
            )
            #expect(inspected.isEmpty)
            #expect(paths.map { $0.vertices } == [[0, 2, 3, 4]])
            #expect(paths.map { $0.vertices } == [[0, 2, 3, 4]])
            #expect(!inspected.contains(5))
        }
    #endif

}
