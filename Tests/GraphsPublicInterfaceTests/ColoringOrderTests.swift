import Graphs
import Testing

struct ColoringOrderTests {
    @Test func aSavedOrderIncludesTheUnassignedExams() {
        let registration = AnyIterator(["Art", "Math", "Physics", "History", "Music"].makeIterator())
        let schedule = GraphColoring(
            vertexColors: ["Math": 1, "History": 1, "Physics": 2],
            vertices: registration,
            isProper: false
        )
        let bySlot = schedule.orderedVertices.grouped(by: schedule)
        #expect(bySlot[nil] == ["Art", "Music"])
        #expect(schedule.orderedVertices == ["Art", "Math", "Physics", "History", "Music"])
        let exams = schedule.vertices
        #expect(exams(1) == bySlot[1])
    }

    @Test func anAssignedNilColorIsDistinctFromNoAssignment() {
        let colors = GraphColoring<Int, Int?>(vertexColors: [1: nil], vertices: [1, 0], isProper: false)
        let groups = colors.orderedVertices.grouped(by: colors)
        #expect(groups[.some(nil)] == [1])
        #expect(groups[nil] == [0])
    }

    @Test func assignmentsAloneSupplyOnlyTheirKeys() {
        let slots = GraphColoring(vertexColors: [3: "AM", 2: "PM", 1: "AM"], isProper: true)
        #expect(Set(slots.orderedVertices) == [1, 2, 3])
        #expect(slots.orderedVertices.filter { slots[$0] == "AM" } == slots.vertices(with: "AM"))
    }
}
