import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct AdjacencyCompletionTests {
    @Test func eachGraphOffersItsOwnNeighborSequenceOnce() throws {
        for receiver in [
            "graph", "lazyRows", "inline", "roads", "roads.reversed()", "roads.undirected()",
            "roads.filterEdges { _ in true }", "roads.retainingEdges([])", "roads.memoized()",
            "inline.indexingIncomingEdges()", "roads.rooted(at: 0)!", "checked",
        ] {
            let client = """
                typealias Roads = WeightedGraph<Int, UInt>
                func run<G: AdjacencyGraph & IncidenceGraph>(
                    _ graph: G, _ lazyRows: LazyIncidenceGraph<Int, SimpleEdge<Int>, [SimpleEdge<Int>]>,
                    _ inline: InlineGraph<Int, SimpleEdge<Int>>, _ roads: Roads, _ checked: CancellableGraphView<Roads>
                ) {
                    _ = \(receiver).1️⃣
                }
                """
            let choices = try completions(in: client).filter { $0.baseName == "adjacentVertices" }
            #expect(choices.map(\.name) == ["adjacentVertices(of:)"], "\(receiver)")
        }
    }
}
