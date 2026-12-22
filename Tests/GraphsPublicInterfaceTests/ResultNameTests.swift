import Graphs
import Testing

/// A result's property counts what its name says.
struct ResultNameTests {
    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func aColoringCountsItsOwnColors() {
            // Two colors suffice for this path. Greedy coloring uses a third in this vertex order.
            let path = WeightedGraph<String, UInt>(vertices: ["a", "d", "b", "c"]) {
                ("a", "b", 1)
                ("b", "c", 1)
                ("c", "d", 1)
            }
            #expect(path.colorGraph(using: .greedy()).colorCount == 3)
            #expect(path.colorGraph(using: .dsatur()).colorCount == 2)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        @Test func theLargestCliqueIsMaximum() {
            // b–d is maximal, because no vertex extends it. Only the triangle is maximum.
            let friends = WeightedGraph<String, UInt> {
                ("a", "b", 1)
                ("b", "c", 1)
                ("a", "c", 1)
                ("b", "d", 1)
            }
            let groups = friends.findCliques()
            #expect(groups.cliqueCount == 2)
            #expect(groups.maximumCliqueSize == 3)
            #expect(groups.maximumCliques.map(Set.init) == [["a", "b", "c"]])
        }
    #endif
}
