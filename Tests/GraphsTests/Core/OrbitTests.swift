import Graphs
import Testing

struct OrbitTests {
    @Test func visitsTheTailAndOneLapThenIndexesAnyStep() {
        let successor = [1, 2, 3, 4, 2]
        var expanded: [Int] = []
        let walk = Orbit(from: 0) { vertex in
            expanded.append(vertex)
            return successor[vertex]
        }

        #expect(expanded == [0, 1, 2, 3, 4])
        #expect(walk.vertices == expanded)
        #expect(walk.cycleStart == 2)
        #expect(walk.period == 3)
        #expect((0 ... 7).map { walk[$0] } == [0, 1, 2, 3, 4, 2, 3, 4])
        #expect(walk[Int.max] == 2 + (Int.max - 2) % 3)
    }

    @Test func fixedPointAtTheStart() {
        let walk = Orbit(from: "home") { $0 }
        #expect(walk.vertices == ["home"])
        #expect(walk.cycleStart == 0)
        #expect(walk.period == 1)
        #expect(walk[1_000_000_000] == "home")
    }

    @Test func includesTheStartingVertexInAPureCycle() {
        let walk = Orbit(from: false) { !$0 }
        #expect(walk.cycleStart == 0)
        #expect(walk.period == 2)
        #expect(walk[2] == false)
    }
}
