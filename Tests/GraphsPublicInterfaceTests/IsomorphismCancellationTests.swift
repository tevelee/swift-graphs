#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    import Graphs
    import Testing

    struct IsomorphismCancellationTests {
        private final class Input: IncidenceGraph, VertexListGraph, EdgeListGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var listings = 0
            var rows = 0
            var resolved = 0
            var cancelInRow = false

            func vertices() -> [Int] {
                listings += 1
                return [0]
            }
            func edges() -> Range<Int> { 0 ..< 3 }
            func outgoingEdges(of vertex: Int) -> Range<Int> {
                rows += 1
                return edges()
            }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? {
                resolved += 1
                if cancelInRow { withUnsafeCurrentTask { $0?.cancel() } }
                return 0
            }
        }

        private final class Trace {
            let stop: Int
            var hashes = 0
            var lateEvents = 0

            init(stop: Int) { self.stop = stop }

            func receive() {
                if Task.isCancelled { lateEvents += 1 }
            }
        }

        private struct Key: Hashable {
            let id: Int
            let trace: Trace

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

            func hash(into hasher: inout Hasher) {
                trace.hashes += 1
                if trace.hashes == trace.stop { withUnsafeCurrentTask { $0?.cancel() } }
                hasher.combine(id)
            }
        }

        private struct Isolates: VertexListGraph, EdgeListGraph, IncidenceGraph {
            typealias VertexDescriptor = Key
            typealias EdgeDescriptor = Int
            let keys: [Key]

            func vertices() -> [Key] { keys }
            func edges() -> [Int] { [] }
            func outgoingEdges(of vertex: Key) -> [Int] { [] }
            func source(of edge: Int) -> Key? { nil }
            func destination(of edge: Int) -> Key? { nil }
        }

        enum Search: CaseIterable, Sendable {
            case aligned, observed, refined, reversed
        }

        @Test(arguments: Search.allCases)
        func hashingAnInterruptedMappingOrLabelTableStopsPublication(_ search: Search) async throws {
            // With no edges, the only hashes are for indexing vertices and publishing results.
            func run(stop: Int) throws -> Int {
                let trace = Trace(stop: stop)
                // Reverse order forces enough rejected pairs to switch to class refinement.
                let count = search == .reversed ? 40 : 3
                let base = Isolates(keys: (0 ..< count).map { Key(id: $0, trace: trace) })
                let graph = try base.withTaskCancellation { $0 }
                let result: [Key: Key]?
                switch search {
                    case .aligned:
                        result = graph.findIsomorphism(to: graph, using: .vf2())
                    case .observed:
                        result = graph.findIsomorphism(to: graph, using: .vf2().observing { _ in trace.receive() })
                    case .refined:
                        result = graph.findIsomorphism(to: graph, using: .weisfeilerLehman().observing { _ in trace.receive() })
                    case .reversed:
                        result = graph.findIsomorphism(to: graph, using: .vf2().matchingVertices { $0.id + $1.id == count - 1 })
                }
                if stop == 0 {
                    #expect(result?.count == count)
                } else {
                    #expect(Task.isCancelled)
                    #expect(result == nil)
                    #expect(trace.hashes == stop)
                    #expect(trace.lateEvents == 0)
                    #expect(base.findIsomorphism(to: base, using: .vf2())?.count == count)
                }
                return trace.hashes
            }

            let hashes = try run(stop: 0)
            for stop in 1 ... hashes {
                _ = try await Task { try run(stop: stop) }.value
            }
        }

        @Test(arguments: [true, false])
        func cancellationAtTheLastParallelEdgeStopsBeforeReassignment(accepted: Bool) async {
            await Task {
                var comparisons = 0
                let result = try? Input().withTaskCancellation { graph in
                    let mapping = graph.findIsomorphism(
                        to: graph,
                        using: .vf2().matchingEdges { left, right in
                            comparisons += 1
                            if left == 2 && right == 2 {
                                withUnsafeCurrentTask { $0?.cancel() }
                                return accepted
                            }
                            return left == right
                        }
                    )
                    #expect(mapping == nil)
                    return mapping != nil
                }
                #expect(result == nil)
                #expect(comparisons == 3)
            }.value
        }

        @Test(arguments: ["before", "row", "examined", "tried", "vertex", "edge", "found"])
        func stopsBeforeFurtherReadsPredicatesOrMappingEvents(stop: String) async {
            await Task {
                let input = Input()
                input.cancelInRow = stop == "row"
                var calls: [String] = []
                func record(_ call: String) {
                    calls.append(call)
                    if call == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let result = try? input.withTaskCancellation { graph in
                    record("before")
                    let mapping = graph.findIsomorphism(
                        to: graph,
                        using: .vf2()
                            .matchingVertices { _, _ in
                                record("vertex")
                                return true
                            }
                            .matchingVertices { _, _ in
                                record("second vertex")
                                return true
                            }
                            .matchingEdges { _, _ in
                                record("edge")
                                return true
                            }
                            .matchingEdges { _, _ in
                                record("second edge")
                                return true
                            }
                            .observing { event in
                                switch event {
                                    case .vertexExamined: record("examined")
                                    case .mappingTried: record("tried")
                                    case .mappingFound: record("found")
                                    default: record("unexpected")
                                }
                            }
                    )
                    #expect(mapping == nil)
                    return mapping != nil
                }
                #expect(result == nil)
                if stop == "row" {
                    #expect(calls == ["before"])
                    #expect(input.rows == 1)
                    #expect(input.resolved == 1)
                } else {
                    #expect(calls.last == stop && calls.filter { $0 == stop }.count == 1)
                }
                if stop == "before" { #expect(input.listings == 0) }
                let ordinary = Input()
                #expect(ordinary.findIsomorphism(to: ordinary, using: .vf2().matchingEdges { _, _ in true }) == [0: 0])
            }.value
        }

        @Test(arguments: ["initial", "vertex", "edge", "label", "iteration", "stable", "predicate"])
        func stopsDuringRefinement(stop: String) async {
            await Task {
                var calls: [String] = []
                func record(_ call: String) {
                    calls.append(call)
                    if call == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let result = try? Input().withTaskCancellation { graph in
                    let mapping = graph.findIsomorphism(
                        to: graph,
                        using: .weisfeilerLehman()
                            .matchingEdges { _, _ in
                                record("predicate")
                                return true
                            }
                            .matchingEdges { _, _ in
                                record("next predicate")
                                return true
                            }
                            .includingIncomingEdges()
                            .observing { event in
                                switch event {
                                    case .vertexLabeled: record(calls.count < 2 ? "initial" : "label")
                                    case .vertexExamined: record("vertex")
                                    case .edgeExamined: record("edge")
                                    case .iterationCompleted: record("iteration")
                                    case .labelsStabilized: record("stable")
                                }
                            }
                    )
                    #expect(mapping == nil)
                    return mapping != nil
                }
                #expect(result == nil)
                #expect(calls.last == stop && calls.filter { $0 == stop }.count == 1)
                let ordinary = Input()
                #expect(ordinary.isIsomorphic(to: ordinary, using: .weisfeilerLehman().matchingVertices { _, _ in true }))
            }.value
        }
    }
#endif
