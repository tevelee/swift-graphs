import Graphs
import Testing

struct EdgeLookupTests {
    private struct Rows: IncidenceGraph, EdgeLookupGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0, 1, 2] : [] }
        func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).count }
        func source(of edge: Int) -> Int? { (0 ... 2).contains(edge) ? 0 : nil }
        func destination(of edge: Int) -> Int? { (0 ... 2).contains(edge) ? min(2, edge + 1) : nil }
    }

    @Test func clientGraphsCanUseTheDefaultRowScan() {
        func first<G: EdgeLookupGraph>(_ graph: G) -> G.EdgeDescriptor? where G.VertexDescriptor == Int {
            graph.edge(from: 0, to: 2)
        }
        let rows = Rows()
        #expect(first(rows) == 1)
        #expect(rows.edge(from: 2, to: 0) == nil)
        #expect(rows.edge(from: 0, to: 0) == nil)
    }

    @Test func storageGuideConfigurationsAreAvailableToClients() {
        func check<S: EdgeStorage>(_ store: S) where S.Vertex == OrderedVertexStorage.Vertex {
            var graph = StorageBackedAdjacencyList(edgeStorage: store)
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            #expect(Array(graph.successors(of: a)) == [b])
            #expect(Array(graph.predecessors(of: b)) == [a])
        }
        check(OrderedEdgeStorage())
        check(OrderedEdgeStorage().cacheInOutEdges())
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            check(CSREdgeStorage())
            check(COOEdgeStorage())
            check(BinaryEdgeStore())
        #endif
    }
}
