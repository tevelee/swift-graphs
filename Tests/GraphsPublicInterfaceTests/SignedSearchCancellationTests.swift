#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct SignedSearchCancellationTests {
        enum Method: CaseIterable, Sendable {
            case bellmanFord, spfa
        }

        private final class Vertex: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

            func hash(into hasher: inout Hasher) {
                hasher.combine(ObjectIdentifier(self))
                onHash?()
            }
        }

        // Reading a row never hashes either endpoint. Once expansion has
        // finished, the next destination hash belongs to the predecessor table.
        private struct Line: IncidenceGraph, VertexListGraph, EdgeListGraph {
            let start: Vertex
            let end: Vertex
            func vertices() -> [Vertex] { [start, end] }
            func edges() -> [Int?] { [nil] }
            func outgoingEdges(of vertex: Vertex) -> [Int?] { vertex === start ? edges() : [] }
            func source(of edge: Int?) -> Vertex? { start }
            func destination(of edge: Int?) -> Vertex? { end }
        }

        @Test(arguments: Method.allCases)
        func interruptionDuringNumberingStopsBeforeTheNextCallback(_ method: Method) async throws {
            try await Task {
                let start = Vertex()
                let end = Vertex()
                let graph = Line(start: start, end: end)
                let view = try graph.withTaskCancellation { $0 }
                var later: [String] = []
                func record(_ action: String) {
                    if Task.isCancelled { later.append(action) }
                }
                start.onHash = { record("start") }
                end.onHash = { record("end") }
                let row: SingleSourceShortestPaths<Vertex, Int?, Int>
                switch method {
                    case .bellmanFord:
                        row = view.shortestPaths(
                            from: start,
                            using: .bellmanFord(weight: .uniform(1)).observing { _ in
                                record("event")
                                withUnsafeCurrentTask { $0?.cancel() }
                            }
                        )
                    case .spfa:
                        row = view.shortestPaths(
                            from: start,
                            using: .spfa(weight: .uniform(1)).observing { event in
                                record("event")
                                // The next hash of the destination looks up its number in the outgoing row.
                                if case .vertexExamined = event {
                                    end.onHash = {
                                        record("end")
                                        withUnsafeCurrentTask { $0?.cancel() }
                                    }
                                }
                            }
                        )
                }
                #expect(Task.isCancelled && later.isEmpty)
                #expect(row.status == .incomplete && row.distances.isEmpty && row.predecessors.isEmpty)
            }.value
        }

        @Test(arguments: Method.allCases)
        func interruptingTheFinalPredecessorDiscardsBothTables(_ method: Method) async throws {
            try await Task {
                let start = Vertex()
                let end = Vertex()
                let graph = Line(start: start, end: end)
                let view = try graph.withTaskCancellation { $0 }
                func arm() {
                    end.onHash = { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let row: SingleSourceShortestPaths<Vertex, Int?, Int>
                switch method {
                    case .bellmanFord:
                        row = view.shortestPaths(
                            from: start,
                            using: .bellmanFord(weight: .uniform(-1)).observing {
                                if case .relaxationIterationCompleted = $0 { arm() }
                            }
                        )
                    case .spfa:
                        row = view.shortestPaths(
                            from: start,
                            using: .spfa(weight: .uniform(-1)).observing {
                                if case .vertexExamined(let vertex) = $0, vertex === end { arm() }
                            }
                        )
                }
                end.onHash = nil
                #expect(Task.isCancelled && row.source === start)
                #expect(row.status == .incomplete && row.distances.isEmpty && row.predecessors.isEmpty)
                let ordinary: SingleSourceShortestPaths<Vertex, Int?, Int>
                switch method {
                    case .bellmanFord: ordinary = graph.shortestPaths(from: start, using: .bellmanFord(weight: .uniform(-1)))
                    case .spfa: ordinary = graph.shortestPaths(from: start, using: .spfa(weight: .uniform(-1)))
                }
                #expect(ordinary.distance(to: end) == .finite(-1))
                #expect(ordinary.path(to: end, in: graph)?.edges == [nil])
            }.value
        }

        private struct Fare: AdditiveArithmetic, Comparable {
            let value: Int
            static let zero = Self(value: 0)

            static func + (lhs: Self, rhs: Self) -> Self {
                withUnsafeCurrentTask { $0?.cancel() }
                return Self(value: lhs.value + rhs.value)
            }

            static func - (lhs: Self, rhs: Self) -> Self { Self(value: lhs.value - rhs.value) }
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.value < rhs.value }
        }

        @Test(arguments: Method.allCases, [false, true])
        func interruptedAdditionDoesNotReportARelaxation(_ method: Method, loop: Bool) async throws {
            try await Task {
                let graph = InlineGraph(edges: [(0, loop ? 0 : 1), (0, 1)])
                let view = try graph.withTaskCancellation { $0 }
                let fare = Fare(value: 1)
                var laterEvents = 0
                func receive() {
                    if Task.isCancelled { laterEvents += 1 }
                }
                let row: SingleSourceShortestPaths<Int, SimpleEdge<Int>, Fare>
                switch method {
                    case .bellmanFord:
                        row = view.shortestPaths(from: 0, using: .bellmanFord(weight: .uniform(fare)).observing { _ in receive() })
                    case .spfa:
                        row = view.shortestPaths(from: 0, using: .spfa(weight: .uniform(fare)).observing { _ in receive() })
                }
                #expect(Task.isCancelled && laterEvents == 0)
                #expect(row.status == .incomplete && row.distances.isEmpty && row.predecessors.isEmpty)
            }.value
        }
    }
#endif
