import Testing

@testable import Graphs

struct DepthLimitedSearchTests {
    static let fixtures: [[[Int]]] = [
        [[1, 2], [3], [4], [], []],
        [[1], [2], [3], []],
        [[0, 1], []],
        [[1, 2], [3], [3], [0], []],
        // Reach 3 at depths three, two and one. Each improvement can extend the suffix.
        [[1, 2, 3], [2], [3], [4], [5], [6], []],
        [[1, 3], [2], [0, 3], [4], [1]],
    ]

    @Test(arguments: fixtures)
    func reopeningMatchesRecursiveDFS(rows: [[Int]]) throws {
        func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String) throws
        where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Equatable {
            let vertices = rows.map { _ in graph.addVertex() }
            // Run once without a policy, then veto each edge in isolation.
            var choices: [G.EdgeDescriptor?] = [nil]
            var edges = Array(repeating: [G.EdgeDescriptor](), count: rows.count)
            for source in rows.indices {
                for target in rows[source] {
                    let inserted = graph.addEdge(from: vertices[source], to: vertices[target])
                    let edge = try #require(inserted)
                    edges[source].append(edge)
                    choices.append(edge)
                }
            }

            for blocked in choices {
                for limit in [0, 1, 2, 3, 4, 5, 100] {
                    var best = Array(repeating: Int.max, count: rows.count)
                    var preorder: [G.VertexDescriptor] = []
                    var treeEdges: [G.EdgeDescriptor] = []
                    func visit(_ vertex: Int, at depth: Int) {
                        if best[vertex] == .max { preorder.append(vertices[vertex]) }
                        best[vertex] = depth
                        guard depth < limit else { return }
                        for (index, child) in rows[vertex].enumerated() where depth + 1 < best[child] {
                            let edge = edges[vertex][index]
                            if edge == blocked { continue }
                            treeEdges.append(edge)
                            visit(child, at: depth + 1)
                        }
                    }
                    visit(0, at: 0)

                    var strategy: DFSOrderedSearch<G> = .dfs().withinDepth(UInt(limit), revisiting: .whenShallower)
                    if let blocked { strategy = strategy.allowingTraversal { $0.via != blocked } }
                    let result = graph.traverse(from: vertices[0], using: strategy)
                    let context: Comment = "\(backend), limit \(limit), veto \(String(describing: blocked))"
                    #expect(result.vertices == preorder, context)
                    #expect(result.edges == treeEdges, context)
                }
            }
        }

        var list = AdjacencyList()
        var matrix = AdjacencyMatrix()
        try check(&list, "List")
        try check(&matrix, "Matrix")
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            var csr = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges())
            var coo = StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges())
            try check(&csr, "CSR")
            try check(&coo, "COO")
        #endif
    }

    @Test func composedObservationsReceiveAllEvents() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3)])
        typealias Graph = InlineGraph<Int, SimpleEdge<Int>>
        typealias Cases = DepthFirstSearch<Graph>.EventCases
        var first: [Int] = []
        var second: [Int] = []
        var firstEdges: [SimpleEdge<Int>] = []
        var secondEdges: [SimpleEdge<Int>] = []
        let observed = DFSOrderedSearch<Graph>(order: .preorder).withinDepth(2, revisiting: .whenShallower)
            .observing(Cases.vertexDiscovered) { first.append($0) }
            .observing(Cases.treeEdgeTraversed) { firstEdges.append($0) }
            .observing(Cases.vertexDiscovered) { second.append($0) }
            .observing(Cases.treeEdgeTraversed) { secondEdges.append($0) }
        let result = observed.traverse(from: 0, in: graph, observation: nil)

        // The second discovery of 2 unlocks 3. Only the result suppresses repeated vertices.
        let expected = [0, 1, 2, 2, 3]
        let edges: [SimpleEdge<Int>] = [
            .init(source: 0, destination: 1), .init(source: 1, destination: 2),
            .init(source: 0, destination: 2), .init(source: 2, destination: 3),
        ]
        #expect(first == expected)
        #expect(second == expected)
        #expect(firstEdges == edges)
        #expect(secondEdges == edges)
        #expect(result.vertices == [0, 1, 2, 3])
        #expect(result.edges == edges)
    }
}
