import Graphs
import Testing

struct FilteredResultKeyTests {
    private let stored = "\u{E9}"
    private let query = "e\u{301}"

    private func check<G: VertexListGraph & IncidenceGraph>(_ result: G) throws where G.VertexDescriptor == String {
        for length in [2, 3] {
            let view = result.filterVertices { $0 == "B" || $0.utf8.count == length }
            let visible = length == 2
            #expect(view.contains(vertex: query) == visible)
            #expect(view.outDegree(of: query) == (visible ? 1 : 0))
            #expect((view.edge(from: query, to: "B") != nil) == visible)
            try view.withTaskCancellation { checked in
                #expect(checked.adjacentVertices(of: query).elementsEqual(visible ? ["B"] : []))
            }
        }
    }

    @Test func aSnapshotUsesItsOwnListedKeys() throws {
        let input = InlineGraph(edges: [(stored, "B")])
        try check(input.snapshot())
        let copy = input.snapshot(reachableFrom: [query])
        let visible = copy.filterVertices { $0 == "B" || $0.utf8.count == 3 }
        #expect(visible.contains(vertex: stored))
        #expect(visible.outDegree(of: stored) == 1)
    }

    @Test func treesAndForestsUseTheIndexedKeys() throws {
        let input = InlineGraph(edges: [(stored, "B")])
        try check(#require(input.rooted(at: stored)))
        try check(#require(input.rootedForest()))
        let undirected = input.indexingIncomingEdges().undirected()
        try check(#require(undirected.tree()))
        try check(#require(undirected.forest()))
        let tree = LazyBinaryTree(root: "A") { vertex in
            switch vertex {
                case "A": (stored, nil)
                case stored: ("B", nil)
                default: (nil, nil)
            }
        }.indexed()
        let subtree = try #require(tree.subtree(rootedAt: query))
        try check(subtree)
        try check(subtree.mirrored())
    }

    @Test func spanningResultsUseTheirCoveredVertices() throws {
        let input = InlineGraph(edges: [(stored, "B")])
        let edges = Array(input.edges())
        try check(#require(MinimumSpanningForest(in: input, vertices: input.vertices(), edges: edges, totalWeight: 1)))
        try check(#require(MinimumSpanningTree(in: input, vertices: input.vertices(), edges: edges, totalWeight: 1)))
    }

    @Test func matchingResultsUseTheirListedPartners() throws {
        let input = InlineGraph(edges: [(stored, "B")])
        let edge = SimpleEdge(source: stored, destination: "B")
        try check(GeneralMatchingResult(vertices: input.vertices(), pairs: [(stored, "B", edge)]))
        let jobs = try #require(input.bipartiteView { $0 == "B" ? .right : .left })
        try check(#require(MatchingResult(matchingEdges: [edge], in: jobs)))
    }
}
