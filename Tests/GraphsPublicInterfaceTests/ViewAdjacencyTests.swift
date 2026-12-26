import Graphs
import Testing

struct ViewAdjacencyTests {
    private func neighbors<G: AdjacencyGraph>(_ graph: G, of vertex: G.VertexDescriptor) -> [G.VertexDescriptor] {
        Array(graph.adjacentVertices(of: vertex))
    }

    @Test func selectionsPreserveOrderAndParallelEdges() throws {
        let roads = WeightedGraph<Int, Int> {
            (0, 1, 7)
            (0, 2, 4)
            (0, 1, 3)
            (0, 0, 5)
            (2, 0, 1)
        }
        let selected = roads.filterEdges { roads[$0] < 6 }
        #expect(neighbors(selected, of: 0) == [2, 1, 0])
        let local = roads.induced(by: [0, 1])
        #expect(neighbors(local, of: 0) == [1, 1, 0])
        #expect(neighbors(local, of: 2).isEmpty)
        let first = try #require(roads.edge(from: 0, to: 1))
        let loop = try #require(roads.edge(from: 0, to: 0))
        #expect(neighbors(roads.retainingEdges([loop, first]), of: 0) == [1, 0])
        let ordered = selected.orderingOutgoingEdges { roads[$0] < roads[$1] }
        #expect(neighbors(ordered, of: 0) == [1, 2, 0])
        #expect(neighbors(ordered.reversed(), of: 0) == [0, 2])
    }

    @Test func undirectedAdjacencyIncludesBothEndsOfALoop() {
        let graph = InlineGraph(edges: [(0, 1), (2, 0), (0, 0)]).indexingIncomingEdges()
        // The index scans vertex 0 before vertex 2, so the loop arrives first.
        #expect(neighbors(graph.reversed(), of: 0) == [0, 2])
        #expect(neighbors(graph.undirected(), of: 0) == [1, 0, 0, 2])
        #expect(neighbors(graph.reversed().filterVertices { $0 != 2 }, of: 0) == [0])
    }

    @Test func mirroredAdjacencyFollowsChildOrder() {
        let tree = LazyBinaryTree(root: 0) { $0 == 0 ? (1, 2) : (nil, nil) }.memoized()
        #expect(neighbors(tree.mirrored(), of: 0) == [2, 1])
    }

    @Test func aPrefixChecksOnlyTheEdgesItNeeds() {
        var checked: [Int] = []
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (0, 3)]).filterEdges { edge in
            checked.append(edge.destination)
            return edge.destination != 1
        }
        let row = graph.adjacentVertices(of: 0)
        #expect(checked.isEmpty)
        #expect(Array(row.prefix(1)) == [2])
        #expect(checked == [1, 2])
        #expect(Array(row) == [2, 3])
        #expect(checked == [1, 2, 1, 2, 3])
    }

    private final class Rows: IncidenceGraph, AdjacencyGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var reads: [Int] = []
        var cancelAt: Int?

        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [1, 2, 3, 4] : [] }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? {
            reads.append(edge)
            if edge == cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
            return edge == 2 ? nil : edge
        }
    }

    @Test func eachCandidateResolvesItsDestinationOnce() {
        let graph = Rows()
        let visible = graph.filterVertices { $0 != 3 }
        #expect(neighbors(visible, of: 0) == [1, 4])
        #expect(graph.reads == [1, 2, 3, 4])
    }

    @Test func cancellationDiscardsTheInterruptedDestination() async {
        await Task {
            let graph = Rows()
            graph.cancelAt = 3
            var visits: [Int] = []
            let result: Void? = try? graph.withTaskCancellation { view in
                visits = Array(view.filterEdges { _ in true }.adjacentVertices(of: 0))
            }
            #expect(result == nil)
            #expect(visits == [1])
            #expect(graph.reads == [1, 2, 3])
        }.value
    }
}
