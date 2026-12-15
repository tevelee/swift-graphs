import Graphs
import Testing

@Test func partitionAndValidationShareTheObservedColoring() throws {
    let graph = InlineGraph(edges: [(0, 1), (2, 1), (2, 1), (4, 3)])
    var examined: [Int] = []
    let bfs = try #require(graph.bipartition(using: .bfs().observing(.vertexExamined) { examined.append($0) }))
    let plain = try #require(graph.bipartition())
    #expect(bfs.left == plain.left)
    #expect(bfs.right == plain.right)
    #expect(Set(examined) == Set(graph.vertices()))
    #expect(examined.count == 5)
    let dfs = try #require(graph.bipartition(using: .dfs()))
    #expect(Set(bfs.left) == Set(dfs.left))
    #expect(Set(bfs.right) == Set(dfs.right))
    let triangle = InlineGraph(edges: [(0, 1), (2, 1), (2, 0)])
    #expect(triangle.bipartition(using: .dfs()) == nil)
    #expect(triangle.bipartition(using: .bfs()) == nil)
    #expect(!triangle.isBipartite(using: .bfs()))
}

@Test func bipartiteBFSExaminesEachUndirectedIncidenceOnce() {
    var base = AdjacencyList()
    let a = base.addVertex()
    let b = base.addVertex()
    base.addEdge(from: a, to: b)
    let graph = base.undirected()
    var sources: [AdjacencyList.VertexDescriptor] = []
    let valid = graph.isBipartite(
        using: .bfs().observing(.edgeExamined) { edge in
            if let source = graph.source(of: edge) { sources.append(source) }
        }
    )
    #expect(valid)
    #expect(sources == [a, b])

    // Filtering out one incidence leaves a directed edge that still joins both sides.
    let directed = graph.filterEdges { $0.flipped }
    #expect(directed.bipartition(using: .bfs())?.right == [b])
}

@Test func bipartiteBFSStopsWhenCancelledDuringColoring() async {
    let examined = await Task {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 4)])
        var seen: [Int] = []
        _ = try? graph.withTaskCancellation { view in
            view.bipartition(
                using: .bfs().observing(.vertexExamined) { vertex in
                    seen.append(vertex)
                    withUnsafeCurrentTask { $0?.cancel() }
                }
            )
        }
        return seen
    }.value
    #expect(examined == [0])
}

@Test func bipartiteChecksPreserveOriginalEdgesWhenFollowingIncomingIncidences() {
    var graph = AdjacencyList()
    let center = graph.addVertex()
    let leaves = (0 ..< 8).map { _ in graph.addVertex() }
    let edges = leaves.compactMap { graph.addEdge(from: $0, to: center) }
    var bfs: [AdjacencyList.EdgeDescriptor] = []
    var dfs: [AdjacencyList.EdgeDescriptor] = []
    #expect(graph.isBipartite(using: .bfs().observing(.edgeExamined) { bfs.append($0) }))
    #expect(graph.isBipartite(using: .dfs().observing(.edgeExamined) { dfs.append($0) }))
    #expect(bfs == edges + edges)
    #expect(dfs == edges.flatMap { [$0, $0] })
}
