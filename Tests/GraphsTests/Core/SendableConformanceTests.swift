import Graphs
import Testing

struct SendableConformanceTests {
    private func detachedCount<Value: Sendable>(
        _ value: Value,
        _ count: @escaping @Sendable (Value) -> Int
    ) async -> Int {
        await Task.detached { count(value) }.value
    }

    // MARK: - Storage backends (no trait guard, always compiled)

    @Test func orderedVertexStorageIsSendable() async {
        var store = OrderedVertexStorage()
        _ = store.addVertex()
        _ = store.addVertex()
        let count = await detachedCount(store) { $0.vertexCount }
        #expect(count == 2)
    }

    @Test func orderedEdgeStorageIsSendable() async {
        var store = OrderedEdgeStorage<Int>()
        _ = store.addEdge(from: 1, to: 2)
        let count = await detachedCount(store) { $0.edgeCount }
        #expect(count == 1)
    }

    @Test func indexedEdgesAreSendable() async {
        var store = CacheInOutEdges(base: OrderedEdgeStorage<Int>())
        _ = store.addEdge(from: 1, to: 2)
        let count = await detachedCount(store) { $0.edgeCount }
        #expect(count == 1)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
        @Test func csrEdgeStorageIsSendable() async {
            var store = CSREdgeStorage<Int>()
            _ = store.addEdge(from: 1, to: 2)
            let count = await detachedCount(store) { $0.edgeCount }
            #expect(count == 1)
        }

        @Test func cooEdgeStorageIsSendable() async {
            var store = COOEdgeStorage<Int>()
            _ = store.addEdge(from: 1, to: 2)
            let count = await detachedCount(store) { $0.edgeCount }
            #expect(count == 1)
        }
    #endif

    // MARK: - InlineGraph (no trait guard)

    @Test func inlineGraphIsSendable() async {
        var graph = InlineGraph<String, SimpleEdge<String>>()
        graph.addEdge(from: "A", to: "B")
        let count = await detachedCount(graph) { $0.edgeCount }
        #expect(count == 1)
    }

    @Test func acyclicGraphIsSendable() async throws {
        var graph = AcyclicGraph<String, Void, Void>()
        try graph.addEdge(from: "A", to: "B")
        let count = await detachedCount(graph) { $0.topologicalOrder.count }
        #expect(count == 2)
    }

    @Test func defaultAdjacencyListCrossesTaskBoundary() async {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        graph.addEdge(from: a, to: b)
        #if compiler(>=6.2)
            let count = await detachedCount(graph) { $0.edgeCount }
        #else
            // Older property bags support transferring this locally created graph to one task.
            let count = await Task.detached { graph.edgeCount }.value
        #endif
        #expect(count == 1)
    }

    // MARK: - GridGraph (trait-gated)

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func gridGraphIsSendable() async {
            let grid = GridGraph(width: 3, height: 3, allowedDirections: .orthogonal)
            let count = await detachedCount(grid) { $0.vertexCount }
            #expect(count == 9)
        }
    #endif

    // MARK: - CompleteGraph (trait-gated)

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
        @Test func completeGraphIsSendable() async {
            let graph = CompleteGraph(vertices: [1, 2, 3])
            let count = await detachedCount(graph) { $0.vertexCount }
            #expect(count == 3)
        }
    #endif
}
