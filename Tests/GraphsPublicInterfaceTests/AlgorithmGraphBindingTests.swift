import Graphs
import Testing

struct AlgorithmGraphBindingTests {
    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func connectedComponentsUseTheReceivingGraph() {
            let empty = AdjacencyList()
            var singleton = empty
            let vertex = singleton.addVertex()
            let dfs = DFSConnectedComponents(on: singleton)
            let unionFind = UnionFindConnectedComponents(on: empty)
            #expect(empty.connectedComponents(using: dfs).components.isEmpty)
            #expect(singleton.connectedComponents(using: unionFind).components == [[vertex]])
            #expect(dfs.connectedComponents().components == [[vertex]])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        @Test func cliqueSearchUsesTheReceivingGraph() {
            var graph = AdjacencyList()
            let strategy = BronKerboschCliqueDetection(on: graph)
            let vertex = graph.addVertex()
            #expect(graph.findCliques(using: strategy).cliques == [[vertex]])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func communityDetectionUsesTheReceivingGraph() {
            var graph = AdjacencyList()
            let strategy = LouvainCommunityDetection(on: graph, resolution: 0.75)
            let vertex = graph.addVertex()
            #expect(graph.detectCommunities(using: strategy).communities == [[vertex]])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func pathsUseTheReceivingGraphsEdges() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let weight = CostDefinition<AdjacencyList, Double>.uniform(4)
            let bellman = BellmanFord(on: graph, edgeWeight: weight)
            let bidirectional = BidirectionalDijkstra(on: graph, edgeWeight: .nonnegative(weight))
            let floyd = FloydWarshall(on: graph, edgeWeight: weight)
            let edge = graph.addEdge(from: a, to: b)!
            var examined = false
            let observed = bellman.observing(.edgeExamined) { if $0 == edge { examined = true } }
            #expect(graph.shortestPath(from: a, to: b, using: observed)?.edges == [edge])
            #expect(examined)
            #expect(graph.shortestPath(from: a, to: b, using: bidirectional)?.edges == [edge])
            #expect(graph.shortestPathsForAllPairs(using: floyd).distance(from: a, to: b) == .finite(4))
            #expect(bellman.shortestPath(from: a, to: b) == nil)
        }
    #endif
}
