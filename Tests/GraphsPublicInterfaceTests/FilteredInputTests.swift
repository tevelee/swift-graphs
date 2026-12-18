import Graphs
import Testing

struct FilteredInputTests {
    private final class Roads: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let listing = AnyIterator((0 ..< 4).makeIterator())
        let rows = [[0], [1, 2], [3], []].map { AnyIterator($0.makeIterator()) }
        var listings = 0
        var opened: [Int] = []

        func vertices() -> AnyIterator<Int> {
            listings += 1
            return listing
        }

        var vertexCount: Int { 4 }
        func edges() -> [Int] { [0, 2] }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            opened.append(vertex)
            return rows[vertex]
        }

        func outDegree(of vertex: Int) -> Int { [1, 2, 1, 0][vertex] }
        func source(of edge: Int) -> Int? { (edge + 1) / 2 }
        func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
        func edgeIdentity(of edge: Int) -> Int { edge / 2 }
    }

    @Test func symmetryKeepsTheOriginalInputsForEveryOrientationMask() {
        for mask in 0 ..< 16 {
            let roads = Roads()
            let view = roads.filterEdges { mask & (1 << $0) != 0 }
            let kept = (0 ..< 4).filter { mask & (1 << $0) != 0 }
            let paired = kept.allSatisfy { kept.contains($0 ^ 1) }
            #expect(roads.listings == 0 && roads.opened.isEmpty)
            #expect(view.exposesBothIncidences == paired)
            #expect(Array(view.vertices()) == [0, 1, 2, 3])
            #expect(Array(view.edges()) == (paired ? kept.filter { $0.isMultiple(of: 2) } : kept))
            #expect(view.vertices().flatMap { view.outgoingEdges(of: $0) } == kept)
            #expect(roads.listings == 1)
            #expect(roads.opened == [0, 1, 2, 3])
        }
    }

    @Test func chainedFiltersReevaluateVisibilityOnTheSameInputs() {
        let roads = Roads()
        let view = roads.filterEdges { _ in true }
        #expect(view.exposesBothIncidences)
        let cut = view.filterVertices { $0 != 2 }.filterEdges { $0 != 0 }
        #expect(!cut.exposesBothIncidences)
        #expect(Array(cut.vertices()) == [0, 1, 3])
        #expect(Array(cut.edges()) == [1])
        #expect(Array(view.outgoingEdges(of: 1)) == [1, 2])
        #expect(roads.listings == 1)
        #expect(roads.opened == [0, 1, 2, 3])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func reverseRouteUsesBothOriginalIncidenceCosts() {
            let roads = Roads()
            let costs = [7, -2, 5, 1]
            let paths = roads.filterEdges { _ in true }.shortestPaths(from: 2, using: .bellmanFord(weight: .edge { costs[$0] }))
            #expect(paths.distance(to: 0) == .finite(-1))
            #expect(roads.listings == 1)
            #expect(roads.opened == [0, 1, 2, 3])
        }
    #endif

    private struct Rows: VertexListGraph, BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let listing = AnyIterator([0, 1].makeIterator())
        let loop: Bool
        var vertexCount: Int { 2 }
        func vertices() -> AnyIterator<Int> { listing }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0] : [] }
        func incomingEdges(of vertex: Int) -> [Int] { vertex == destination(of: 0) ? [0] : [] }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { loop ? 0 : 1 }
    }

    @Test(arguments: [true, false])
    func checkingSymmetryKeepsTheListingForAnUndirectedView(paired: Bool) {
        let view = Rows(loop: false).undirected().filterEdges { paired || $0.flipped }
        #expect(view.exposesBothIncidences == paired)
        #expect(Array(view.undirected().vertices()) == [0, 1])
        #expect(view.outDegree(of: 0) == (paired ? 1 : 0))
        #expect(view.outDegree(of: 1) == 1)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func traversalKeepsTheRootsAfterCheckingSymmetry() {
            func view(loop: Bool = false) -> FilteredGraphView<UndirectedGraphView<Rows>> {
                Rows(loop: loop).undirected().filterEdges { _ in true }
            }

            #expect(!view(loop: true).isBipartite(using: .dfs()))
            #expect(view().connectedComponents(using: .dfs()).components == [[0, 1]])
            #expect(view().articulationPoints(using: .tarjan()).bridges.count == 1)
        }
    #endif
}
