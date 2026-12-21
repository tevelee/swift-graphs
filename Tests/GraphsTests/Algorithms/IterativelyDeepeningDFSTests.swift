import Testing

@testable import Graphs

struct IterativelyDeepeningDFSTests {

    struct Fixture: Sendable, CustomStringConvertible {
        let description: String
        let edges: [(Int, Int)]
        /// Minimum hop count from vertex zero, or nil for an unreachable vertex.
        let depths: [UInt?]

        static let examples: [Fixture] = [
            Fixture(description: "singleton", edges: [], depths: [0]),
            Fixture(description: "cycle", edges: [(0, 1), (1, 2), (2, 0)], depths: [0, 1, 2]),
            Fixture(description: "isolate", edges: [(0, 1), (1, 2)], depths: [0, 1, 2, nil]),
            Fixture(description: "fork", edges: [(0, 1), (0, 2), (1, 3)], depths: [0, 1, 1, 2]),
            Fixture(description: "tree", edges: [(0, 1), (0, 2), (1, 3), (2, 4)], depths: [0, 1, 1, 2, 2]),
            Fixture(description: "chain", edges: [(0, 1), (1, 2), (2, 3)], depths: [0, 1, 2, 3]),
            Fixture(description: "shortcut", edges: [(0, 1), (0, 2), (1, 2), (2, 3), (3, 0)], depths: [0, 1, 1, 2]),
        ]
    }

    @Test(arguments: Fixture.examples)
    func depthLimitsAcrossBackends(_ fixture: Fixture) {
        func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
        where G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues, G.VertexDescriptor: Hashable {
            let vertices = fixture.depths.indices.map { _ in graph.addVertex() }
            for (from, to) in fixture.edges { graph.addEdge(from: vertices[from], to: vertices[to]) }
            let root = vertices[0]
            let bfs = graph.traverse(from: root, using: .bfs())

            for limit: UInt? in [0, 1, 2, 3, nil] {
                var expectedDepths: [G.VertexDescriptor: UInt] = [:]
                for (vertex, depth) in zip(vertices, fixture.depths) {
                    if let depth, depth <= (limit ?? .max) { expectedDepths[vertex] = depth }
                }
                let expected = Set(expectedDepths.keys)
                let context = "\(backend), limit \(String(describing: limit))"
                let traversal = graph.traverse(from: root, using: .iterativelyDeepeningDFS(maxDepth: limit))
                #expect(traversal.vertices.count == expected.count, "\(context)")
                #expect(Set(traversal.vertices) == expected, "\(context)")
                if expected.count == 1 { #expect(traversal.edges.isEmpty, "\(context)") }
                if limit == nil { #expect(Set(traversal.vertices) == Set(bfs.vertices), "\(context)") }

                var yielded: [G.VertexDescriptor] = []
                var depths: [UInt] = []
                for result in graph.search(from: root, using: .iterativelyDeepeningDFS(maxDepth: limit)) {
                    yielded.append(result.currentVertex)
                    depths.append(result.depth())
                }
                #expect(yielded.first == root, "\(context)")
                #expect(Set(yielded) == expected, "\(context)")
                #expect(yielded.count == expected.count, "\(context)")
                #expect(depths == yielded.compactMap { expectedDepths[$0] }, "\(context)")
                #expect(depths == depths.sorted(), "\(context)")
            }
        }
        var list = AdjacencyList()
        check(&list, "list")
        var matrix = AdjacencyMatrix()
        check(&matrix, "matrix")
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            var csr = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges())
            check(&csr, "CSR")
            var coo = StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges())
            check(&coo, "COO")
        #endif
    }

    @Test func bothFormsStopExactlyAtTheRequestedDepth() {
        var graph = AdjacencyList()
        let chain = (0 ... 100).map { _ in graph.addVertex() }
        for index in 1 ... 100 { graph.addEdge(from: chain[index - 1], to: chain[index]) }

        let expected = Array(chain.prefix(51))
        let traversal = graph.traverse(from: chain[0], using: .iterativelyDeepeningDFS(maxDepth: 50))
        let search = graph.search(from: chain[0], using: .iterativelyDeepeningDFS(maxDepth: 50))
        #expect(traversal.vertices == expected)
        #expect(search.map(\.currentVertex) == expected)
    }

    @Test func iterativelyDeepeningDFS_WithObservation_CallsCorrectly() {
        var graph = AdjacencyList()
        let root = graph.addVertex()
        let a = graph.addVertex()
        let b = graph.addVertex()

        graph.addEdge(from: root, to: a)
        graph.addEdge(from: root, to: b)

        var discoveredVertices: [AdjacencyList.VertexDescriptor] = []
        var examinedEdges: [AdjacencyList.EdgeDescriptor] = []

        let algorithm = IterativelyDeepeningDFSSearch<AdjacencyList>()
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.vertexDiscovered) { vertex in
                discoveredVertices.append(vertex)
            }
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.edgeExamined) { edge in
                examinedEdges.append(edge)
            }

        _ = graph.traverse(from: root, using: algorithm)

        #expect(discoveredVertices.count == 3)
        #expect(examinedEdges.count == 4)  // The depth-1 pass reaches every leaf without a cutoff.
    }

    @Test func iterativelyDeepeningDFSSearch_WithObservation_CallsCorrectly() {
        var graph = AdjacencyList()
        let root = graph.addVertex()
        let a = graph.addVertex()

        graph.addEdge(from: root, to: a)

        var discoveredVertices: [AdjacencyList.VertexDescriptor] = []
        var examinedEdges: [AdjacencyList.EdgeDescriptor] = []

        graph.search(from: root, using: .iterativelyDeepeningDFS())
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.vertexDiscovered) {
                discoveredVertices.append($0)
            }
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.edgeExamined) {
                examinedEdges.append($0)
            }
            .forEach { _ in }

        // Both passes discover the root and examine its edge. Only the second reaches the child.
        #expect(discoveredVertices == [root, root, a])
        #expect(examinedEdges.count == 2)
    }

    @Test func shorterRouteReopensVertexWithinSameDepthLimit() throws {
        var graph = AdjacencyList()
        let root = graph.addVertex()
        let branch = graph.addVertex()
        let shared = graph.addVertex()
        let leaf = graph.addVertex()
        graph.addEdge(from: root, to: branch)
        graph.addEdge(from: root, to: shared)
        graph.addEdge(from: branch, to: shared)
        graph.addEdge(from: shared, to: leaf)
        graph.addEdge(from: shared, to: root)

        let limited = graph.traverse(from: root, using: .dfs().withinDepth(2, revisiting: .whenShallower))
        let eager = graph.traverse(from: root, using: .iterativelyDeepeningDFS())
        let lazy = graph.search(from: root, using: .iterativelyDeepeningDFS(maxDepth: 2))
        #expect(limited.vertices == [root, branch, shared, leaf])
        #expect(eager.vertices == limited.vertices)
        let result = try #require(lazy.first { $0.currentVertex == leaf })
        #expect(result.depth() == 2)
        #expect(result.vertices(to: leaf, in: graph) == [root, shared, leaf])

        let veto = IterativelyDeepeningDFSSearch<AdjacencyList>(maxDepth: 2)
            .allowingTraversal { $0.from != root || $0.to != shared }
        #expect(!graph.search(from: root, using: veto).contains { $0.currentVertex == leaf })
    }

    @Test func exhaustedSingletonRequiresOnePass() {
        var graph = AdjacencyList()
        let root = graph.addVertex()
        var discoveries = 0
        let search = graph.search(from: root, using: .iterativelyDeepeningDFS())
            .observing(DepthFirstSearch<AdjacencyList>.EventCases.vertexDiscovered) { _ in discoveries += 1 }
        #expect(search.map(\.currentVertex) == [root])
        #expect(discoveries == 1)
    }

    @Test func breakingLazySearchStopsBeforeTheNextDepth() {
        var expanded: [Int] = []
        let graph = LazyIncidenceGraph(neighbors: { (vertex: Int) -> [Int] in
            expanded.append(vertex)
            return [vertex + 1]
        })
        var examined: [Int] = []
        let prefix = graph.search(
            from: 0,
            using: .iterativelyDeepeningDFS().observing(.vertexExamined) { examined.append($0) }
        ).prefix(2)
        #expect(prefix.map(\.currentVertex) == [0, 1])
        #expect(examined == [0, 0, 1])
        #expect(expanded == [0, 1])
    }

    @Test func explicitDepthLimitBeyondOneThousandIsHonored() {
        let deepest = 1002
        let graph = LazyIncidenceGraph(neighbors: { (vertex: Int) in
            vertex < deepest ? [vertex + 1] : []
        })
        var last: Int?
        for result in graph.search(from: 0, using: .iterativelyDeepeningDFS(maxDepth: UInt(deepest))) {
            last = result.currentVertex
        }
        #expect(last == deepest)
    }
}
