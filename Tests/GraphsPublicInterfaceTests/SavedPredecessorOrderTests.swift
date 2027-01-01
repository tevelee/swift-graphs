import Graphs
import Testing

struct SavedPredecessorOrderTests {
    private final class Roads: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var rows = 0

        func outgoingEdges(of vertex: Int) -> [Int] {
            rows += 1
            return vertex == 0 ? [1, 2] : []
        }

        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { edge }
    }

    private func saved(order: [Int]) -> SingleSourceShortestPaths<Int, Int, Int> {
        .init(source: 0, vertexOrder: order, distances: [0: .finite(0), 1: .finite(4), 2: .finite(9), 3: .infinite], predecessors: [1: 1, 2: 2])
    }

    @Test func aSavedOrderSufficesOnAnIncidenceGraph() throws {
        let roads = Roads()
        let routes = BoundPaths(graph: roads, paths: saved(order: [2, 0, 3, 1]))
        let tree = try #require(routes.tree())
        #expect(Array(tree.children(of: 0)) == [2, 1])
        let copy = try #require(routes.makePredecessorGraph())
        #expect(Array(copy.vertices()) == [2, 0, 1])
        #expect(copy[2] == 9)
        #expect(!tree.contains(vertex: 3))
        #expect(roads.rows == 0)
    }

    @Test func bothProjectionsNeedACompleteOrder() {
        let roads = Roads()
        for order in [[0, 1], [1, 2], [0, 1, 1, 2], [0, 0, 1, 2], []] {
            let routes = BoundPaths(graph: roads, paths: saved(order: order))
            #expect(routes.tree() == nil)
            #expect(routes.makePredecessorGraph() == nil)
        }
        let row = SingleSourceShortestPaths<Int, Int, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(4)],
            predecessors: [1: 1],
            hasNegativeCycle: false
        )
        let unordered = BoundPaths(graph: roads, paths: row)
        #expect(unordered.tree() == nil)
        #expect(unordered.makePredecessorGraph() == nil)
        #expect(unordered.path(to: 1)?.edges == [1])
        #expect(roads.rows == 0)
    }

    @Test func copyingRequiresNoEqualityOnEdgeDescriptors() throws {
        struct Road {
            let from: Int
            let to: Int
        }
        struct Map: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Road
            func outgoingEdges(of vertex: Int) -> [Road] { vertex == 0 ? [Road(from: 0, to: 1)] : [] }
            func source(of edge: Road) -> Int? { edge.from }
            func destination(of edge: Road) -> Int? { edge.to }
        }

        let row = SingleSourceShortestPaths<Int, Road, Int>(
            source: 0,
            vertexOrder: [1, 0],
            distances: [0: .finite(0), 1: .finite(2)],
            predecessors: [1: Road(from: 0, to: 1)]
        )
        let copy = try #require(BoundPaths(graph: Map(), paths: row).makePredecessorGraph())
        let edge = try #require(copy.edge(from: 0, to: 1))
        #expect(copy[edge].to == 1)
        #expect(Array(copy.vertices()) == [1, 0])
    }

    @Test func aGenericCallerCanStillUseTheGraphListing() throws {
        func check<G: IncidenceGraph>(_ graph: G) throws where G.VertexDescriptor == Int, G.EdgeDescriptor == SimpleEdge<Int> {
            let row = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(
                source: 0,
                distances: [0: .finite(0), 1: .finite(1), 2: .finite(1)],
                predecessors: [1: .init(source: 0, destination: 1), 2: .init(source: 0, destination: 2)],
                hasNegativeCycle: false
            )
            let routes = BoundPaths(graph: graph, paths: row)
            let tree = try #require(routes.tree())
            #expect(Array(tree.children(of: 0)) == [2, 1])
            let copy = try #require(routes.makePredecessorGraph())
            #expect(Array(copy.vertices()) == [2, 0, 1])
        }
        try check(InlineGraph(vertices: [2, 0, 1], edges: [(0, 1), (0, 2)]))
    }
}
