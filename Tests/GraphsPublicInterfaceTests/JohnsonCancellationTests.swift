#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct JohnsonCancellationTests {
        private final class Probe {
            var counting = false
            var hashes = 0
            var armed = false
            var additions = 0
            var lateEvents = 0

            func add() {
                guard armed else { return }
                additions += 1
                if additions == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }

        private struct Vertex: Hashable {
            let id: Int
            let probe: Probe

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

            func hash(into hasher: inout Hasher) {
                hasher.combine(id)
                if probe.counting { probe.hashes += 1 }
                guard probe.armed, id != 0 else { return }
                if id == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                if id > 1 { probe.lateEvents += 1 }
            }
        }

        private struct Offers: IncidenceGraph, VertexListGraph {
            let count: Int
            let probe = Probe()
            var cancelOnDestination = false
            var start: Vertex { Vertex(id: 0, probe: probe) }
            var end: Vertex { Vertex(id: 2, probe: probe) }
            // Include enough isolates for the descriptor index to use hashing.
            var vertexCount: Int { 128 }
            func vertices() -> [Vertex] { (0 ..< vertexCount).map { Vertex(id: $0, probe: probe) } }
            func outgoingEdges(of vertex: Vertex) -> Range<Int> { 0 ..< (vertex == start ? count : 0) }
            func source(of edge: Int) -> Vertex? { start }
            func destination(of edge: Int) -> Vertex? {
                if cancelOnDestination {
                    probe.armed = true
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                return end
            }
        }

        @Test func cheaperParallelOffersDoNotRehashTheDestination() {
            func hashes(for count: Int) -> Int {
                let graph = Offers(count: count)
                let strategy = Johnson<Offers, Int>(weight: .edge { count - $0 }).observing { event in
                    switch event {
                        case .dijkstraStarted(let source): graph.probe.counting = source == graph.start
                        case .dijkstraCompleted: graph.probe.counting = false
                        default: break
                    }
                }
                let table = graph.shortestPathsForAllPairs(using: strategy)
                #expect(table.distance(from: graph.start, to: graph.end) == .finite(1))
                #expect(table.path(from: graph.start, to: graph.end, in: graph)?.edges == [count - 1])
                #expect(table.predecessors[graph.end]?.isEmpty == true)
                return graph.probe.hashes
            }
            #expect(hashes(for: 256) == hashes(for: 1))
        }

        @Test func cancelledDestinationSkipsIndexLookup() async throws {
            try await Task {
                let graph = Offers(count: 1, cancelOnDestination: true)
                let view = try graph.withTaskCancellation { $0 }
                let table = view.shortestPathsForAllPairs(using: .johnson(weight: .uniform(1)))
                #expect(Task.isCancelled && table.distances.isEmpty && table.predecessors.isEmpty)
                #expect(graph.probe.lateEvents == 0)
            }.value
        }

        @Test func numericRowsStopBeforeHashingAnotherDestination() async {
            await Task {
                let probe = Probe()
                let vertices = (0 ... 256).map { Vertex(id: $0, probe: probe) }
                let graph = InlineGraph(edges: vertices.dropFirst().map { (vertices[0], $0) })
                _ = try? graph.withTaskCancellation { view in
                    let result = view.shortestPathsForAllPairs(
                        using: .johnson(weight: .uniform(1.0)).observing { event in
                            if case .dijkstraStarted(let source) = event, source.id == 0 { probe.armed = true }
                        }
                    )
                    #expect(result.distances.isEmpty && result.predecessors.isEmpty)
                }
                #expect(Task.isCancelled)
                #expect(probe.lateEvents == 0)
            }.value
        }

        private struct Distance: Comparable, AdditiveArithmetic {
            let value: Int
            let probe: Probe?

            static var zero: Self { Self(value: 0, probe: nil) }
            static func == (lhs: Self, rhs: Self) -> Bool { lhs.value == rhs.value }
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.value < rhs.value }
            static func + (lhs: Self, rhs: Self) -> Self {
                let probe = lhs.probe ?? rhs.probe
                probe?.add()
                return Self(value: lhs.value + rhs.value, probe: probe)
            }

            static func - (lhs: Self, rhs: Self) -> Self {
                Self(value: lhs.value - rhs.value, probe: lhs.probe ?? rhs.probe)
            }
        }

        @Test(arguments: [false, true])
        func cancellationInsideCapturedRow(reweighting: Bool) async {
            await Task {
                let graph = InlineGraph(edges: (1 ... 256).map { (0, $0) })
                let probe = Probe()
                _ = try? graph.withTaskCancellation { view in
                    let weight = Distance(value: 1, probe: probe)
                    let result = view.shortestPathsForAllPairs(
                        using: .johnson(weight: .uniform(weight)).observing { event in
                            if Task.isCancelled { probe.lateEvents += 1 }
                            switch event {
                                case .edgeReweighted where reweighting: probe.armed = true
                                case .dijkstraStarted where !reweighting: probe.armed = true
                                default: break
                            }
                        }
                    )
                    #expect(result.distances.isEmpty && result.predecessors.isEmpty)
                }
                #expect(Task.isCancelled)
                #expect(probe.additions == 1)
                #expect(probe.lateEvents == 0)
            }.value
        }
    }
#endif
