import Graphs
import PropertyBased
import Testing

/// Orbits of random successor tables against a naive walk.
@Suite(.replaySeed)
struct OrbitProperties {
    /// Both strategies record the walk up to its first repeat, the step where the cycle starts, one
    /// discovery event per recorded vertex and a matching cycle event. The subscript repeats the walk
    /// for any number of steps.
    @Test func orbitsMatchANaiveWalk() async {
        let tables = zip(Replay.probe, Gen.int(in: 1 ... 12), Gen.int(in: 0 ... 11).array(of: 12), Gen.int(in: 0 ... 11))
            .map { _, n, raw, start in (table: raw.prefix(n).map { $0 % n }, start: start % n) }
        await propertyCheck(count: iterations, input: tables) { input in
            let (table, start) = input
            var walk = [start]
            while !walk.dropLast().contains(walk.last!) { walk.append(table[walk.last!]) }
            let expectedStart = walk.firstIndex(of: walk.removeLast())!
            for (name, strategy) in [("firstVisit", OrbitStrategy.firstVisit), ("floyd", .floyd)] {
                var discovered: [Int] = []
                var cycles: [String] = []
                let observation = AlgorithmObservation<OrbitEvent<Int>> { event in
                    switch event {
                        case .vertexDiscovered(let v): discovered.append(v)
                        case .cycleDetected(let s, let p): cycles.append("start \(s), period \(p)")
                    }
                }
                let orbit = strategy.orbit(from: start, table: table, observation: observation)
                let steps = (0 ..< 3 * table.count).map { orbit[$0] }
                var naive = [start]
                while naive.count < steps.count { naive.append(table[naive.last!]) }
                let expectedCycle = "start \(expectedStart), period \(walk.count - expectedStart)"
                let holds =
                    orbit.vertices == walk && orbit.cycleStart == expectedStart && steps == naive && discovered == walk
                    && cycles == [expectedCycle]
                verify(
                    holds,
                    else: Counterexample(
                        summary: "the \(name) orbit differs from the walk",
                        representation: "Orbit<Int>",
                        call: "Orbit(from: \(start), using: .\(name)()) { table[$0] }",
                        spec: GraphSpec(vertexCount: 0, arcs: []),
                        expected: "vertices \(walk), cycle \(expectedCycle), steps \(naive), events \(walk) and \(expectedCycle)",
                        actual: "vertices \(orbit.vertices), cycle start \(orbit.cycleStart), steps \(steps), events \(discovered) and \(cycles)",
                        assertion: "result.vertices == \(walk) && result.cycleStart == \(expectedStart)",
                        input: "successor table \(table), start \(start)",
                        setup: ["let table = \(table)"]
                    )
                )
            }
        }
    }
}

/// The two built-in strategies, for iteration in a test.
enum OrbitStrategy {
    case firstVisit, floyd

    func orbit(from start: Int, table: [Int], observation: AlgorithmObservation<OrbitEvent<Int>>) -> Orbit<Int> {
        switch self {
            case .firstVisit: FirstVisitOrbit<Int>().orbit(from: start, successor: { table[$0] }, observation: observation)
            case .floyd: FloydOrbit<Int>(by: ==).orbit(from: start, successor: { table[$0] }, observation: observation)
        }
    }
}
