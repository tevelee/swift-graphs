import Graphs
import Testing

struct OrbitStrategyTests {
    @Test func bothStrategiesFindTheExactTailAndPeriod() {
        for tail in 0 ... 6 {
            for period in 1 ... 8 {
                let count = tail + period
                func next(_ vertex: Int) -> Int { vertex + 1 == count ? tail : vertex + 1 }
                let firstVisit = Orbit(from: 0, using: .firstVisit(), successor: next)
                let floyd = Orbit(from: 0, using: .floyd(), successor: next)
                for orbit in [firstVisit, floyd] {
                    #expect(orbit.vertices == Array(0 ..< count))
                    #expect(orbit.cycleStart == tail)
                    #expect(orbit.period == period)
                    #expect(orbit[Int.max] == tail + (Int.max - tail) % period)
                }
            }
        }
    }

    private struct Phase: Equatable {
        var index: Int
    }

    @Test func floydUsesEqualityWithoutHashing() {
        let orbit = Orbit(from: Phase(index: 0), using: .floyd()) { phase in
            Phase(index: phase.index == 2 ? 1 : phase.index + 1)
        }
        #expect(orbit.vertices.map(\.index) == [0, 1, 2])
        #expect(orbit.cycleStart == 1)
        #expect(orbit[100].index == 2)
    }

    @Test func customEqualityKeepsTheFirstRepresentativeOfEachState() {
        struct Visit {
            let phase: Int
            let step: Int
        }
        let orbit = Orbit(from: Visit(phase: 0, step: 0), using: .floyd(by: { $0.phase == $1.phase })) {
            Visit(phase: 1 - $0.phase, step: $0.step + 1)
        }
        #expect(orbit.vertices.map(\.step) == [0, 1])
        #expect(orbit[42].step == 0)
    }

    @Test func observationsReportOneLapInVisitOrder() {
        func check<A: OrbitAlgorithm>(_ strategy: A) where A.Vertex == Int, A.Event == OrbitEvent<Int> {
            var recorded: [Int] = []
            var events: [String] = []
            _ = Orbit(
                from: 0,
                using: strategy.observing(.vertexDiscovered) { recorded.append($0) }.observing { event in
                    switch event {
                        case .vertexDiscovered(let vertex): events.append("visit \(vertex)")
                        case .cycleDetected(let start, let period): events.append("cycle \(start) \(period)")
                    }
                }
            ) { [1, 2, 1][$0] }
            #expect(recorded == [0, 1, 2])
            #expect(events == ["visit 0", "visit 1", "visit 2", "cycle 1 2"])
        }
        check(.firstVisit())
        check(.floyd())
    }

    private enum Failure: Error { case unavailable }

    @Test func successorErrorsPropagateFromEveryPhase() {
        func check<A: OrbitAlgorithm>(_ strategy: A) where A.Vertex == Int {
            let transitions = [1, 2, 3, 1]
            var calls = 0
            _ = Orbit(from: 0, using: strategy) {
                calls += 1
                return transitions[$0]
            }
            for stop in 1 ... calls {
                var attempted = 0
                #expect(throws: Failure.unavailable) {
                    try Orbit(from: 0, using: strategy) {
                        attempted += 1
                        if attempted == stop { throw Failure.unavailable }
                        return transitions[$0]
                    }
                }
                #expect(attempted == stop)
            }
        }
        check(.firstVisit())
        check(.floyd())
    }

    /// A client strategy using a linear search for previously seen vertices.
    private struct LinearScan<Vertex: Equatable>: OrbitAlgorithm {
        typealias Event = Vertex

        func orbit(
            from start: Vertex,
            successor: (Vertex) throws -> Vertex,
            observation: AlgorithmObservation<Vertex>?
        ) rethrows -> Orbit<Vertex> {
            var vertices: [Vertex] = []
            var vertex = start
            while true {
                if let index = vertices.firstIndex(of: vertex) {
                    return Orbit(vertices: vertices, cycleStart: index)
                }
                vertices.append(vertex)
                observation?.receive(vertex)
                vertex = try successor(vertex)
            }
        }
    }

    @Test func clientStrategyCanConstructAnOrbitAndPublishItsOwnEvents() {
        var visited: [Phase] = []
        let orbit = Orbit(from: Phase(index: 0), using: LinearScan().observing { visited.append($0) }) {
            Phase(index: min($0.index + 1, 2))
        }
        #expect(visited.map(\.index) == [0, 1, 2])
        #expect(orbit.vertices == visited)
        #expect(orbit.cycleStart == 2)
        #expect(orbit.period == 1)
    }
}
