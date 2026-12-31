import Graphs
import Testing

// Keep the type requirements of the Graph Concepts tables honest at the module boundary.
struct CapabilityMatrixTests {
    private func outgoing<G: IncidenceGraph>(_ graph: G, from vertex: G.VertexDescriptor) where G.VertexDescriptor: Hashable {
        #expect(graph.shortestPath(from: vertex, to: vertex)?.vertices == [vertex])
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            #expect(graph.shortestPath(from: vertex, to: vertex, weight: .unit)?.edges.isEmpty == true)
        #endif
    }

    private func listed<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
        #expect(graph.isConnected())
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            _ = graph.contractionHierarchy(weight: .unit)
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            _ = graph.stronglyConnectedComponents()
            _ = graph.topologicalSort()
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            _ = graph.maximumMatching(using: .blossom())
        #endif
    }

    private func finite<G: IncidenceGraph & VertexListGraph & EdgeListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
        listed(graph)
        for vertex in graph.vertices().prefix(1) {
            outgoing(graph, from: vertex)
            #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                _ = graph.shortestPath(from: vertex, to: vertex, using: .bellmanFord(weight: .uniform(1)))
            #endif
        }
    }

    private func indexed<G: BidirectionalGraph & VertexListGraph & EdgeListGraph>(_ graph: G)
    where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        finite(graph)
        _ = graph.reversed()
        _ = graph.undirected()
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            for vertex in graph.vertices().prefix(1) {
                _ = graph.shortestPath(from: vertex, to: vertex, using: .bidirectionalDijkstra(weight: .unit))
            }
        #endif
    }

    @Test func representationCapabilities() {
        let lazy = LazyIncidenceGraph { (v: Int) in v == 0 ? [1] : [] }
        outgoing(lazy, from: 0)
        listed(lazy.withVertices([0, 1]))
        finite(lazy.snapshot(reachableFrom: [0]))
        finite(InlineGraph(edges: [(0, 1)]))
        indexed(AdjacencyList())
        indexed(AdjacencyMatrix())
        indexed(KeyedGraph<String, NoValue, Int>())
        #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
            indexed(GridGraph(width: 2, height: 2))
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
            indexed(BipartiteAdjacencyList())
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
            indexed(CompleteGraph(vertexCount: 3))
            indexed(CompleteGraph(leftCount: 3, rightCount: 3))
            indexed(CompleteBipartiteGraph(leftCount: 3, rightCount: 3))
        #endif
    }
}
