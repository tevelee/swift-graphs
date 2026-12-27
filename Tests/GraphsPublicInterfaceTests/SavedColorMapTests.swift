import Graphs
import Testing

struct SavedColorMapTests {
    @Test func uncoloredAndUnknownVerticesShareTheMissingGroup() {
        let coloring = GraphColoring(vertexColors: ["A": "blue", "C": "blue"], vertices: ["A", "B", "C"], isProper: false)
        let groups = ["C", "B", "A", "outside", "C"].grouped(by: coloring)
        #expect(groups["blue"] == ["C", "A", "C"])
        #expect(groups[nil] == ["B", "outside"])
        #expect(coloring["A"] == coloring.color(for: "A"))
    }

    @Test func anAssignedOptionalColorIsDistinctFromNoAssignment() {
        let coloring = GraphColoring<String, Int?>(vertexColors: ["A": nil], isProper: true)
        let colors = ["A", "unknown"].map(coloring)
        #expect(colors == [.some(nil), .none])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func aSavedScheduleGroupsExamsInRegistrationOrder() {
            let conflicts = InlineGraph(edges: [("Math", "Physics"), ("Physics", "Chemistry")])
            let schedule = conflicts.coloring()
            let bySlot = ["Chemistry", "Math", "Physics"].grouped(by: schedule)
            #expect(bySlot[schedule["Physics"]] == ["Physics"])
            #expect(bySlot[schedule["Math"]] == ["Chemistry", "Math"])
            #expect(bySlot[nil] == nil)
        }
    #endif
}
