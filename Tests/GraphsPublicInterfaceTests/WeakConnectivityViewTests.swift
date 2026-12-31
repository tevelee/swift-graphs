import Graphs
import Testing

struct WeakConnectivityViewTests {
    private final class Roads: UndirectedIncidenceGraph, VertexListGraph {
        let listing = AnyIterator([0, 1, 2].makeIterator())
        var listings = 0
        var opened: [Int] = []

        var vertexCount: Int { 3 }
        func vertices() -> AnyIterator<Int> {
            listings += 1
            return listing
        }

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            let repeated = opened.contains(vertex)
            opened.append(vertex)
            return AnyIterator((repeated ? [] : [[0], [1, 2], [3]][vertex]).makeIterator())
        }

        func outDegree(of vertex: Int) -> Int { vertex == 1 ? 2 : 1 }
        func source(of edge: Int) -> Int? { [0, 1, 1, 2][edge] }
        func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
        func edgeIdentity(of edge: Int) -> Int { edge / 2 }
    }

    @Test(arguments: 0 ..< 16)
    func weakConnectivityKeepsEitherDirectionOfEachLink(mask: Int) {
        // The only cuts to check on 0 — 1 — 2 isolate one of the endpoints.
        let connected = mask & 3 != 0 && mask & 12 != 0
        for dfs in [true, false] {
            let roads = Roads()
            let graph = roads.filterEdges { mask & (1 << $0) != 0 }
            let actual = dfs ? graph.isConnected() : graph.isConnected(using: .bfs())
            #expect(actual == connected)
            #expect(roads.listings == 1)
            #expect(roads.opened.sorted() == [0, 1, 2])
        }
    }

    private struct RootOnly: TraversalAlgorithm {
        typealias Graph = Roads
        typealias Event = Never

        func traverse(from source: Int, in graph: Roads, observation: AlgorithmObservation<Never>?) -> TraversalResult<Int, Int> {
            .init(vertices: [source], edges: [])
        }
    }

    @Test func aCustomTraversalMayLeaveSymmetricRowsUnexpanded() {
        #expect(Roads().isConnected(using: .traversing(using: RootOnly())))
        #expect(!Roads().isConnected(using: .traversing(using: RootOnly(), startingVertex: 0)))
    }
}
