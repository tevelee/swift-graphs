import Graphs
import Testing

private actor Snapshot<Value: Sendable> {
    var value: Value

    init(_ value: Value) { self.value = value }
}

private actor MatrixSearch {
    let graph: AdjacencyMatrix
    let start: AdjacencyMatrix.Vertex

    init() {
        var graph = AdjacencyMatrix()
        start = graph.addVertex()
        let end = graph.addVertex()
        graph.addEdge(from: start, to: end)
        self.graph = graph
    }

    func visit() -> TraversalResult<AdjacencyMatrix.Vertex, AdjacencyMatrix.Edge> {
        graph.traverse(from: start, using: .bfs())
    }
}

struct GraphSnapshotTests {
    @Test func actorCanPublishMatrixTraversal() async {
        let search = MatrixSearch()
        let snapshot = Snapshot(await search.visit())
        let result = await snapshot.value
        #expect(result.vertices.count == 2)
        #expect(result.edges.count == 1)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func lazyViewsAndTheirTraversedEdgesCrossIsolation() async {
            let grid = GridGraph(width: 2, height: 1, allowedDirections: [.right])
            let left = GridGraph.Vertex(x: 0, y: 0)
            let right = GridGraph.Vertex(x: 1, y: 0)
            let reversed = await Snapshot(grid.reversed()).breadthFirst(from: right)
            let undirected = await Snapshot(grid.undirected()).breadthFirst(from: right)
            #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
                let complement = await Snapshot(grid.complement()).breadthFirst(from: right)
            #endif
            #expect(reversed.vertices == [right, left])
            #expect(undirected.edges.first?.flipped == true)
            #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
                #expect(complement.edges.first?.destination == left)
            #endif
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
        @Test func cachedCoordinateStorageKeepsSnapshotAcrossMutation() async {
            var store = COOEdgeStorage<Int>().indexed()
            let edge = store.addEdge(from: 0, to: 1)
            let snapshot = Snapshot(store)
            store.remove(edge: edge)
            let saved = await snapshot.value
            #expect(saved.edges().contains(edge))
            #expect(store.edgeCount == 0)
        }
    #endif
}

extension Snapshot where Value: IncidenceGraph, Value.VertexDescriptor: Hashable & Sendable, Value.EdgeDescriptor: Sendable {
    fileprivate func breadthFirst(from start: Value.VertexDescriptor) -> TraversalResult<Value.VertexDescriptor, Value.EdgeDescriptor> {
        value.traverse(from: start, using: .bfs())
    }
}
