import Graphs
import Testing

struct ConnectedInputTests {
    private final class Input: IncidenceGraph, VertexListGraph {
        let edges: [(Int, Int)]
        var vertexCount: Int { 3 }
        var listings = 0
        var opened: [Int] = []

        init(_ edges: [(Int, Int)]) { self.edges = edges }

        func vertices() -> AnyIterator<Int> {
            listings += 1
            return AnyIterator((0 ..< (listings == 1 ? vertexCount : 0)).makeIterator())
        }

        func outgoingEdges(of v: Int) -> AnyIterator<Int> {
            let repeated = opened.contains(v)
            opened.append(v)
            return AnyIterator(edges.indices.filter { !repeated && edges[$0].0 == v }.makeIterator())
        }

        func source(of edge: Int) -> Int? { edges[edge].0 }
        func destination(of edge: Int) -> Int? { edges[edge].1 }
        func outDegree(of v: Int) -> Int { edges.filter { $0.0 == v }.count }
    }

    @Test func weakTraversalCanChangeDirectionAfterReachingASink() {
        let edges = [(1, 0), (1, 2)]
        let graph = Input(edges)
        #expect(graph.isConnected())
        #expect(graph.listings == 1)
        #expect(graph.opened.sorted() == [0, 1, 2])

        let rooted = Input(edges)
        #expect(!rooted.isConnected(using: .bfs().startingAt(0)))
        #expect(rooted.listings == 0)
        #expect(rooted.opened == [0])
        #expect(Input(edges).isConnected(using: .dfs().startingAt(1)))
    }

    private struct RootOnly: TraversalAlgorithm {
        typealias Graph = Input
        typealias Event = Never

        func traverse(from source: Int, in graph: Input, observation: AlgorithmObservation<Never>?) -> TraversalResult<Int, Int> {
            .init(vertices: [source], edges: [])
        }
    }

    @Test func aCustomTraversalMayLeaveTheFirstRowUnexpanded() {
        let edges = [(0, 1), (0, 2)]
        #expect(Input(edges).isConnected(using: .traversing(using: RootOnly())))
        #expect(!Input(edges).isConnected(using: .traversing(using: RootOnly(), startingVertex: 0)))
    }

    @Test(arguments: [true, false])
    func weakConnectivityMatchesAllThreeVertexCuts(filtered: Bool) {
        for mask in 0 ..< 512 {
            let edges = (0 ..< 9).compactMap { mask & (1 << $0) == 0 ? nil : ($0 / 3, $0 % 3) }
            // On three vertices every nontrivial cut isolates a singleton.
            let connected = (0 ..< 3).allSatisfy { v in edges.contains { ($0.0 == v) != ($0.1 == v) } }
            for dfs in [true, false] {
                let graph = Input(edges)
                let actual: Bool
                if filtered {
                    let view = graph.filterVertices { _ in true }
                    actual = dfs ? view.isConnected(using: .dfs()) : view.isConnected(using: .bfs())
                } else {
                    actual = dfs ? graph.isConnected(using: .dfs()) : graph.isConnected(using: .bfs())
                }
                guard actual == connected, graph.listings == 1, graph.opened.sorted() == [0, 1, 2] else {
                    Issue.record("Edges \\(edges), DFS \\(dfs), expected \\(connected), got \\(actual), rows \\(graph.opened)")
                    return
                }
            }
        }
    }
}
