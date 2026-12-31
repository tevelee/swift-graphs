import Graphs
import Testing

struct NearestMappedGoalTests {
    private struct Gate {
        let index: Int
    }

    private struct Hops: MutablePropertyMap {
        var values: [Int?] = [nil, nil, nil, nil]
        subscript(gate: Gate) -> Int? {
            get { values[gate.index] }
            set { values[gate.index] = newValue }
        }
    }

    @Test func oneMapEntryPerDiscoveryWithoutVertexEquality() {
        var reads: [Int] = []
        var tested: [Int] = []
        func read(_ index: Int) -> Gate {
            reads.append(index)
            return Gate(index: index)
        }
        func exit(_ gate: Gate) -> Bool {
            tested.append(gate.index)
            return gate.index == 2
        }
        let gates = LazyIncidenceGraph { (_: Gate) in [1, 1, 2, 3].lazy.map(read) }
        var distances = Hops()
        #expect(gates.shortestDistance(from: Gate(index: 0), until: exit, storingIn: &distances) == 1)
        #expect(reads == [1, 1, 2])
        #expect(tested == [0, 1, 2])
        #expect(distances.values == [0, 1, 1, nil])

        reads.removeAll()
        tested.removeAll()
        distances = Hops()
        let starts = AnyIterator([0, 0, 2, 3].lazy.map(read).makeIterator())
        #expect(gates.shortestDistance(fromAnyOf: starts, until: exit, storingIn: &distances) == 0)
        #expect(reads == [0, 0, 2])
        #expect(tested == [0, 2])
        #expect(distances.values == [0, nil, 0, nil])
    }

    @Test func emptySourcesAndUnreachableGoals() {
        let gates = LazyIncidenceGraph { (gate: Gate) in [Gate(index: 1 - gate.index)] }
        var distances = Hops()
        #expect(gates.shortestDistance(fromAnyOf: [], until: { _ in true }, storingIn: &distances) == nil)
        #expect(distances.values == [nil, nil, nil, nil])
        #expect(gates.shortestDistance(from: Gate(index: 0), until: { $0.index == 2 }, storingIn: &distances) == nil)
        #expect(distances.values == [0, 1, nil, nil])
    }

    @Test(arguments: [false, true])
    func cancellingThePredicateKeepsTheLastLabelAndStopsPullingEdges(matches: Bool) async {
        await Task {
            var reads: [Int] = []
            let gates = LazyIncidenceGraph { (_: Gate) in
                [1, 2, 3].lazy.map { index in
                    reads.append(index)
                    return Gate(index: index)
                }
            }
            var distances = Hops()
            func goal(_ gate: Gate) -> Bool {
                guard gate.index == 1 else { return false }
                withUnsafeCurrentTask { $0?.cancel() }
                return matches
            }
            #expect(throws: CancellationError.self) {
                try gates.withTaskCancellation { graph in
                    let starts = [Gate(index: 0)]
                    let distance = graph.shortestDistance(fromAnyOf: starts, until: goal, storingIn: &distances)
                    #expect(distance == nil)
                }
            }
            #expect(reads == [1])
            #expect(distances.values == [0, 1, nil, nil])
        }.value
    }
}
