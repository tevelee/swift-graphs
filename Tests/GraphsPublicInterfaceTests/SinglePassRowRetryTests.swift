import Graphs
import Testing

struct SinglePassRowRetryTests {
    enum Direction: Int, CaseIterable, Sendable {
        case outgoing, incoming, adjacent
    }

    private final class Input: BidirectionalGraph, AdjacencyGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var opened: [Direction] = []
        var pulls: [Int] = []
        var stop: Int? = 2
        var onStop: (() -> Void)?

        func read(_ row: Direction, at vertex: Int) -> AnyIterator<Int> {
            let start = row.rawValue * 10
            if vertex != 0 { return AnyIterator([99].makeIterator()) }
            opened.append(row)
            var cursor = (0 ..< 4).makeIterator()
            return AnyIterator { [self] in
                guard let offset = cursor.next() else { return nil }
                pulls.append(start + offset)
                if offset == stop {
                    onStop?()
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                return start + offset
            }
        }

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> { read(.outgoing, at: vertex) }
        func incomingEdges(of vertex: Int) -> AnyIterator<Int> { read(.incoming, at: vertex) }
        func adjacentVertices(of vertex: Int) -> AnyIterator<Int> { read(.adjacent, at: vertex) }
        func inDegree(of vertex: Int) -> Int { 4 }
        func outDegree(of vertex: Int) -> Int { 4 }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 0 }
    }

    @MainActor
    @Test(arguments: [nil, 1, 2] as [Int?])
    func interruptedDirectionsShareOneVertexSlot(capacity: Int?) async throws {
        let input = Input()
        let checked = try input.withTaskCancellation { $0 }
        let graph = capacity.map { checked.memoized(capacity: $0) } ?? checked.memoized()
        let copy = graph
        for direction in Direction.allCases {
            await Task { @MainActor in
                switch direction {
                    case .outgoing: #expect(graph.outgoingEdges(of: 0).isEmpty)
                    case .incoming: #expect(graph.incomingEdges(of: 0).isEmpty)
                    case .adjacent: #expect(graph.adjacentVertices(of: 0).isEmpty)
                }
                #expect(Task.isCancelled)
            }.value
        }
        #expect(input.pulls == [0, 1, 2, 10, 11, 12, 20, 21, 22])
        #expect(copy.adjacentVertices(of: 0) == [20, 21, 22, 23])
        #expect(copy.incomingEdges(of: 0) == [10, 11, 12, 13])
        #expect(copy.outgoingEdges(of: 0) == [0, 1, 2, 3])
        #expect(graph.outDegree(of: 0) == 4)
        #expect(graph.inDegree(of: 0) == 4)
        #expect(graph.adjacentVertices(of: 0).count == 4)
        #expect(input.opened == Direction.allCases)
        #expect(input.pulls == [0, 1, 2, 10, 11, 12, 20, 21, 22, 23, 13, 3])
    }

    @MainActor
    @Test func anErasedLazyCollectionCanAlsoBeIssuedOnlyOnce() async throws {
        final class Line: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var opened = 0

            func outgoingEdges(of vertex: Int) -> some Collection<Int> {
                opened += 1
                let row = (0 ..< (opened == 1 ? 4 : 0)).lazy.map { edge in
                    if edge == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                    return edge
                }
                return AnyCollection(row)
            }

            func outDegree(of vertex: Int) -> Int { 4 }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { edge + 1 }
        }

        let line = Line()
        let cached = try line.withTaskCancellation { $0.memoized() }
        await Task { @MainActor in
            #expect(cached.outgoingEdges(of: 0).isEmpty)
            #expect(Task.isCancelled)
        }.value
        #expect(cached.outgoingEdges(of: 0) == [0, 1, 2, 3])
        #expect(line.opened == 1)
    }

    @MainActor
    @Test func aProviderCanCancelWhileReturningItsOnlyArray() async throws {
        final class Line: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var opened = 0

            func outgoingEdges(of vertex: Int) -> [Int] {
                opened += 1
                guard opened == 1 else { return [] }
                withUnsafeCurrentTask { $0?.cancel() }
                return [1, 2, 3]
            }

            func outDegree(of vertex: Int) -> Int { 3 }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { edge }
        }

        let line = Line()
        let cached = try line.withTaskCancellation { $0.memoized() }
        await Task { @MainActor in
            #expect(cached.outgoingEdges(of: 0).isEmpty)
            #expect(Task.isCancelled)
        }.value
        #expect(cached.outgoingEdges(of: 0) == [1, 2, 3])
        #expect(line.opened == 1)
    }

    enum Expiration: CaseIterable, Sendable { case disabled, eviction, invalidation, duringRead }

    @MainActor
    @Test(arguments: Expiration.allCases)
    func interruptedRowsExpireWithTheirVertex(expiration: Expiration) async throws {
        let input = Input()
        let graph = try input.withTaskCancellation { $0.memoized(capacity: expiration == .disabled ? 0 : 1) }
        if expiration == .duringRead { input.onStop = { graph.invalidate() } }
        await Task { @MainActor in
            #expect(graph.outgoingEdges(of: 0).isEmpty)
            #expect(Task.isCancelled)
        }.value
        input.onStop = nil
        input.stop = nil
        if expiration == .eviction { #expect(graph.incomingEdges(of: 1) == [99]) }
        if expiration == .invalidation { graph.invalidate() }
        #expect(graph.outgoingEdges(of: 0) == [0, 1, 2, 3])
        #expect(input.opened == [.outgoing, .outgoing])
        #expect(input.pulls == [0, 1, 2, 0, 1, 2, 3])
    }

    enum Retry: CaseIterable, Sendable { case checked, plain, cancelledPlain }

    @MainActor
    @Test(arguments: Retry.allCases)
    func existingCacheStopsAndResumesWithTheReadersPolicy(retry: Retry) async throws {
        for direction in Direction.allCases {
            let input = Input()
            let graph = input.memoized(capacity: 1)
            let start = direction.rawValue * 10
            let expected = Array(start ..< start + 4)
            func read<G: BidirectionalGraph & AdjacencyGraph>(_ view: G) -> [Int]
            where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
                switch direction {
                    case .outgoing: Array(view.outgoingEdges(of: 0))
                    case .incoming: Array(view.incomingEdges(of: 0))
                    case .adjacent: Array(view.adjacentVertices(of: 0))
                }
            }

            await Task { @MainActor in
                do {
                    try graph.withTaskCancellation { view in
                        #expect(read(view).isEmpty)
                        #expect(input.pulls == Array(expected.prefix(3)))
                        if retry == .cancelledPlain {
                            #expect(read(view.base) == expected)
                        }
                    }
                    Issue.record("Expected CancellationError")
                } catch {
                    #expect(error is CancellationError)
                }
            }.value
            if retry == .checked {
                let row = try graph.withTaskCancellation { read($0) }
                #expect(row == expected)
            }
            #expect(read(graph) == expected)
            #expect(input.opened == [direction])
            #expect(input.pulls == expected)
        }
    }

    @MainActor
    @Test(arguments: [false, true])
    func nestedReadsStopAtTheSourceAndResumeThroughEitherCache(clearOuter: Bool) async throws {
        let input = Input()
        let inner = input.memoized(capacity: 1)
        let outer = inner.memoized(capacity: 1)
        for direction in Direction.allCases {
            await Task { @MainActor in
                _ = try? outer.withTaskCancellation { view in
                    switch direction {
                        case .outgoing: #expect(Array(view.outgoingEdges(of: 0)).isEmpty)
                        case .incoming: #expect(Array(view.incomingEdges(of: 0)).isEmpty)
                        case .adjacent: #expect(Array(view.adjacentVertices(of: 0)).isEmpty)
                    }
                }
                #expect(Task.isCancelled)
            }.value
        }
        #expect(input.pulls == [0, 1, 2, 10, 11, 12, 20, 21, 22])
        if clearOuter {
            outer.invalidate()
            #expect(inner.outgoingEdges(of: 0) == [0, 1, 2, 3])
        }
        try outer.withTaskCancellation { view in
            #expect(Array(view.outgoingEdges(of: 0)) == [0, 1, 2, 3])
            #expect(Array(view.incomingEdges(of: 0)) == [10, 11, 12, 13])
            #expect(Array(view.adjacentVertices(of: 0)) == [20, 21, 22, 23])
        }
        #expect(inner.adjacentVertices(of: 0) == [20, 21, 22, 23])
        #expect(input.opened == Direction.allCases)
    }

    @MainActor
    @Test func zeroCapacityStopsWithoutKeepingTheCursor() async throws {
        let input = Input()
        let graph = input.memoized(capacity: 0)
        await Task { @MainActor in
            _ = try? graph.withTaskCancellation { $0.outDegree(of: 0) }
            #expect(input.pulls == [0, 1, 2])
        }.value
        input.stop = nil
        #expect(graph.outgoingEdges(of: 0) == [0, 1, 2, 3])
        #expect(input.opened == [.outgoing, .outgoing])
    }
}
