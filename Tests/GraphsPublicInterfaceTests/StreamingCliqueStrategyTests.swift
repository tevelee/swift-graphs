import Graphs
import Testing

struct StreamingCliqueStrategyTests {
    private typealias Network = InlineGraph<Int, SimpleEdge<Int>>

    private struct Saved<G: IncidenceGraph & VertexListGraph>: MaximalCliqueSequenceAlgorithm where G.VertexDescriptor: Hashable {
        typealias Graph = G
        typealias Event = Int
        let groups: [[G.VertexDescriptor]]

        func maximalCliques(in graph: G) -> AlgorithmResults<[G.VertexDescriptor], Int> {
            AlgorithmResults { observation in
                var iterator = groups.enumerated().makeIterator()
                return AnyIterator {
                    guard let (index, group) = iterator.next() else { return nil }
                    observation?.receive(index)
                    return group
                }
            }
        }
    }

    @Test func aStreamAlsoSuppliesTheCollectedResult() {
        let graph = InlineGraph(edges: [(1, 2), (2, 3)])
        let groups = [[2, 3], [1, 2]]
        var events: [Int] = []
        let strategy = Saved<Network>(groups: groups).observing { events.append($0) }
        let stream = strategy.maximalCliques(in: graph)
        #expect(events.isEmpty)
        #expect(Array(stream.prefix(1)) == [[2, 3]])
        #expect(events == [0])
        events = []
        #expect(strategy.cliques(in: graph).cliques == groups)
        #expect(events == [0, 1])
        #expect(Array(stream) == groups)
        #expect(events == [0, 1, 0, 1])

        #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
            events = []
            #expect(Array(graph.maximalCliques(using: strategy).prefix(1)) == [[2, 3]])
            #expect(graph.cliques(using: strategy).cliques == groups)
            #expect(events == [0, 0, 1])
        #endif
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        private struct Specialized: MaximalCliqueSequenceAlgorithm {
            typealias Graph = Network
            typealias Event = String

            func maximalCliques(in graph: Graph) -> AlgorithmResults<[Int], String> {
                AlgorithmResults { observation in
                    observation?.receive("stream")
                    return AnyIterator([[1, 2]].makeIterator())
                }
            }

            func cliques(in graph: Graph, observation: AlgorithmObservation<String>?) -> CliqueDetectionResult<Int> {
                observation?.receive("collected")
                return CliqueDetectionResult(cliques: [[1, 2]])
            }
        }

        @Test func anObservedStrategyCanSpecializeCollection() {
            let graph = InlineGraph(edges: [(1, 2)])
            var events: [String] = []
            let strategy = Specialized().observing { events.append($0) }
            #expect(graph.cliques(using: strategy).cliques == [[1, 2]])
            #expect(Array(graph.maximalCliques(using: strategy)) == [[1, 2]])
            #expect(events == ["collected", "stream"])
        }
    #endif

    @Test func cancellationWhileCheckingMembersStopsTheCurrentCliqueAndTheStream() async throws {
        final class Probe {
            var armed = false
            var laterMembers = 0

            func read(_ id: Int) {
                guard armed else { return }
                if id == 0 {
                    withUnsafeCurrentTask { $0?.cancel() }
                } else {
                    laterMembers += 1
                }
            }
        }

        struct Member: Hashable {
            let id: Int
            let probe: Probe

            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.probe.read(lhs.id)
                rhs.probe.read(rhs.id)
                return lhs.id == rhs.id
            }

            func hash(into hasher: inout Hasher) {
                probe.read(id)
                hasher.combine(id)
            }
        }

        try await Task {
            typealias Board = InlineGraph<Member, SimpleEdge<Member>>
            let probe = Probe()
            let first = Member(id: 0, probe: probe)
            let second = Member(id: 1, probe: probe)
            let last = Member(id: 2, probe: probe)
            let board = Board(edges: [(first, second), (second, last)])
            let checked = try board.withTaskCancellation { $0 }
            let groups = [[first, first, second], [second, last]]
            var requested: [Int] = []
            let strategy = Saved<CancellableGraphView<Board>>(groups: groups).observing { requested.append($0) }
            probe.armed = true
            let result = strategy.cliques(in: checked)
            probe.armed = false

            #expect(Task.isCancelled)
            #expect(result.cliques.isEmpty)
            #expect(requested == [0])
            #expect(probe.laterMembers == 0)
            let ordinary = Saved(groups: groups).cliques(in: board)
            #expect(ordinary.cliques == [[first, second], [second, last]])
        }.value
    }

    @Test func largeCliquesStopHashingAtTheInterruptedMember() async throws {
        final class Probe {
            var stop: Int?
            var hashes = 0
            var lateHashes = 0
        }

        struct Member: Hashable {
            let id: Int
            let probe: Probe

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

            func hash(into hasher: inout Hasher) {
                if let stop = probe.stop {
                    if Task.isCancelled {
                        probe.lateHashes += 1
                    } else {
                        probe.hashes += 1
                        if probe.hashes == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                }
                hasher.combine(id)
            }
        }

        // Interrupt each first insertion, including ones that would grow a table
        // built without knowing the number of members.
        for stop in 1 ... 65 {
            try await Task {
                typealias Board = InlineGraph<Member, SimpleEdge<Member>>
                let probe = Probe()
                let members = (0 ..< 65).map { Member(id: $0, probe: probe) }
                let board = Board(vertices: members, edges: [])
                let checked = try board.withTaskCancellation { $0 }
                let strategy = Saved<CancellableGraphView<Board>>(groups: [members])
                probe.stop = stop
                let result = strategy.cliques(in: checked)
                #expect(Task.isCancelled)
                #expect(result.cliques.isEmpty)
                #expect(probe.lateHashes == 0)
            }.value
        }
    }

    @Test func collectingWithCancellationEnabledKeepsFirstOccurrencesWithinEachClique() throws {
        let graph = InlineGraph(edges: [(1, 2), (2, 3)])
        let checked = try graph.withTaskCancellation { $0 }
        let groups = [[2, 3, 2], [1, 2, 1], [3], [2, 3]]
        let result = Saved(groups: groups).cliques(in: checked)
        #expect(result.cliques == [[2, 3], [1, 2], [3], [2, 3]])
    }

    @Test func cancellationDiscardsThePrefixAndStopsRequestingCliques() async throws {
        try await Task {
            let graph = InlineGraph(edges: [(1, 2), (2, 3), (3, 4)])
            let checked = try graph.withTaskCancellation { $0 }
            let groups = [[1, 2], [2, 3], [3, 4]]
            var events: [Int] = []
            let strategy = Saved<CancellableGraphView<Network>>(groups: groups).observing { index in
                events.append(index)
                if index == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            }
            #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
                let result = checked.cliques(using: strategy)
            #else
                let result = strategy.cliques(in: checked)
            #endif
            #expect(events == [0, 1])
            #expect(result.cliques.isEmpty)
            #expect(Saved(groups: groups).cliques(in: graph).cliques == groups)
        }.value
    }
}
