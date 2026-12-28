import Graphs
import Testing

struct ColoringDescriptionTests {
    private struct Slot: Hashable, CustomStringConvertible {
        let room: Int
        var description: String { "AM" }
    }

    @Test func equalColorLabelsUseThePrintedMembersToBreakTies() {
        let timetable = GraphColoring(
            vertexColors: [3: Slot(room: 1), 2: Slot(room: 2), 1: Slot(room: 3), 10: Slot(room: 2)],
            isProper: false
        )
        #expect(timetable.description == "AM: 1\nAM: 2, 10\nAM: 3\nnot proper")
    }

    private final class Counter {
        var hashes = 0
    }

    private struct Exam: Hashable, CustomStringConvertible {
        let id: Int
        let counter: Counter
        var description: String { String(id) }

        func hash(into hasher: inout Hasher) {
            counter.hashes += 1
            hasher.combine(id)
        }

        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    }

    @Test func printingDoesNotLookUpEveryExamForEverySlot() {
        let counter = Counter()
        let slots = 0 ..< 64
        let assignments = Dictionary(uniqueKeysWithValues: slots.map { (Exam(id: $0, counter: counter), $0) })
        let schedule = GraphColoring(vertexColors: assignments, isProper: true)
        counter.hashes = 0
        #expect(schedule.description == slots.map { "\($0): \($0)" }.joined(separator: "\n"))
        #expect(counter.hashes <= slots.count)
    }
}
