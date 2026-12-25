#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ExpandedRowTests {
        private final class Stream: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var cancelAtDestination: Int?
            var cancelOnOpen = false
            var reads = 0
            var pulls: [Int] = []

            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
                reads += 1
                if cancelOnOpen && reads == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                var row = (0 ..< (reads == 1 ? 5 : 0)).makeIterator()
                return AnyIterator {
                    guard let edge = row.next() else { return nil }
                    self.pulls.append(edge)
                    return edge
                }
            }

            func outDegree(of vertex: Int) -> Int { 5 }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? {
                if edge == cancelAtDestination {
                    cancelAtDestination = nil
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                return edge == 0 ? nil : (edge == 4 ? 2 : 1)
            }
        }

        @Test(arguments: [false, true])
        func lookupAndTraversalShareTransitions(lookupFirst: Bool) {
            let input = Stream()
            var calls: [Int] = []
            let view = input.expanded(initialState: 0) { state, edge in
                calls.append(edge)
                return edge == 1 ? nil : state + 1
            }
            let start = view.start(at: 0)
            let graph = view.memoized()
            let copy = graph
            if lookupFirst {
                for _ in 0 ..< 2 {
                    #expect(graph.edge(from: start, to: .init(vertex: 1, state: 1))?.edge == 2)
                }
                #expect(input.pulls == [0, 1, 2])
                #expect(calls == [1, 2])
            }
            #expect(copy.outgoingEdges(of: start).map(\.edge) == [2, 3, 4])
            #expect(graph.edge(from: start, to: .init(vertex: 1, state: 1))?.edge == 2)
            #expect(graph.edge(from: start, to: .init(vertex: 2, state: 1))?.edge == 4)
            #expect(graph.edge(from: start, to: .init(vertex: 1, state: 2)) == nil)
            #expect(input.reads == 1)
            #expect(calls == [1, 2, 3, 4])
        }

        @Test(arguments: 0 ... 2)
        func eachSourceStateUsesOneCacheEntry(capacity: Int) {
            let input = InlineGraph(edges: [(0, 1), (0, 2)])
            var states: [Bool] = []
            let view = input.expanded(initialState: false) { state, _ in
                states.append(state)
                return !state
            }
            let graph = view.memoized(capacity: capacity)
            let start = view.start(at: 0)
            for _ in 0 ..< 2 {
                #expect(graph.edge(from: start, to: .init(vertex: 1, state: true)) != nil)
            }
            #expect(states.count == (capacity == 0 ? 2 : 1))
            #expect(graph.edge(from: .init(vertex: 0, state: true), to: view.start(at: 1)) != nil)
            states.removeAll()
            #expect(graph.outDegree(of: start) == 2)
            #expect(states == (capacity == 2 ? [false] : [false, false]))
            graph.invalidate()
            states.removeAll()
            #expect(graph.edge(from: start, to: .init(vertex: 1, state: true)) != nil)
            #expect(states == [false])
        }

        @MainActor
        @Test(arguments: [false, true], [false, true])
        func cancellingWhileOpeningKeepsTheUnconsumedRow(lookupFirst: Bool, checkedInput: Bool) async throws {
            let input = Stream()
            input.cancelOnOpen = true
            func check<G: IncidenceGraph>(_ base: G) async throws where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
                let view = base.expanded(initialState: 0) { state, edge in state + edge }
                let start = view.start(at: 0)
                let graph = try view.withTaskCancellation { $0.memoized() }
                await Task { @MainActor in
                    if lookupFirst {
                        #expect(graph.edge(from: start, to: .init(vertex: 1, state: 1)) == nil)
                    } else {
                        #expect(graph.outgoingEdges(of: start).isEmpty)
                    }
                }.value
                #expect(input.pulls.isEmpty)
                #expect(graph.edge(from: start, to: .init(vertex: 1, state: 1))?.edge == 1)
                #expect(graph.outgoingEdges(of: start).map(\.edge) == [1, 2, 3, 4])
                #expect(input.reads == 1)
            }
            if checkedInput {
                try await check(input.withTaskCancellation { $0 })
            } else {
                try await check(input)
            }
        }

        @MainActor
        @Test func aCancelledDestinationReadKeepsTheNextEdgeForRetry() async throws {
            let input = Stream()
            var calls: [Int] = []
            let view = input.expanded(initialState: 0) { state, edge in
                calls.append(edge)
                return state + 1
            }
            let start = view.start(at: 0)
            let graph = try view.withTaskCancellation { $0.memoized() }
            #expect(graph.edge(from: start, to: .init(vertex: 1, state: 1))?.edge == 1)
            input.cancelAtDestination = 3
            await Task { @MainActor in
                #expect(graph.outgoingEdges(of: start).isEmpty)
            }.value
            #expect(calls == [1, 2])
            #expect(input.pulls == [0, 1, 2, 3])
            #expect(graph.outgoingEdges(of: start).map(\.edge) == [1, 2, 3, 4])
            #expect(calls == [1, 2, 3, 4])
            #expect(input.reads == 1)
        }

        @MainActor
        @Test(arguments: [false, true], 1 ... 4)
        func interruptedTransitionCanResume(lookupFirst: Bool, stop: Int) async throws {
            let input = Stream()
            var calls: [Int] = []
            let view = try input.withTaskCancellation { graph in
                graph.expanded(initialState: 0) { state, edge in
                    calls.append(edge)
                    if calls.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    return edge == 1 ? nil : state + 1
                }
            }
            let start = view.start(at: 0)
            let graph = view.memoized(capacity: 1)
            await Task { @MainActor in
                if lookupFirst {
                    #expect(graph.edge(from: start, to: .init(vertex: 2, state: 1)) == nil)
                } else {
                    #expect(graph.outgoingEdges(of: start).isEmpty)
                }
            }.value
            #expect(calls == Array(1 ... stop))
            #expect(graph.edge(from: start, to: .init(vertex: 2, state: 1))?.edge == 4)
            #expect(graph.outgoingEdges(of: start).map(\.edge) == [2, 3, 4])
            #expect(calls == Array(1 ... stop) + Array(stop ... 4))
            #expect(input.reads == 1)
        }
    }
#endif
