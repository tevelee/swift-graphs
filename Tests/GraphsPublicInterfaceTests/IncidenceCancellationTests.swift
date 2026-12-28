import Graphs
import Testing

struct IncidenceCancellationTests {
    private final class Probe: IncidenceGraph, VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = SimpleEdge<Int>

        var lists = 0
        var rows: [Int] = []
        var reads = 0
        var cancelAt = 3
        var cancelInIterator = false

        func vertices() -> ClosedRange<Int> {
            lists += 1
            return 0 ... 32
        }

        func outgoingEdges(of vertex: Int) -> some Sequence<EdgeDescriptor> {
            rows.append(vertex)
            return (1 ... 32).lazy.map { target in
                if self.cancelInIterator && target == self.cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
                return EdgeDescriptor(source: vertex, destination: target)
            }
        }

        func outDegree(of vertex: Int) -> Int { 32 }
        func source(of edge: EdgeDescriptor) -> Int? { read(edge.source) }
        func destination(of edge: EdgeDescriptor) -> Int? { read(edge.destination) }

        private func read(_ vertex: Int) -> Int? {
            reads += 1
            if !cancelInIterator && reads == cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
            return vertex
        }
    }

    enum Index: CaseIterable, Sendable {
        case incoming, weak, snapshot

        fileprivate func build<G: IncidenceGraph & VertexListGraph>(_ graph: G) -> Int
        where G.VertexDescriptor == Int, G.EdgeDescriptor: Hashable {
            switch self {
                case .incoming: graph.indexingIncomingEdges().inDegree(of: 1)
                case .weak: graph.weakNeighborIndex().count
                case .snapshot: graph.snapshot().edgeCount
            }
        }
    }

    @Test(arguments: Index.allCases, [0, 3])
    func bufferedRowsStopAtTheCancellingEndpoint(_ index: Index, limit: Int) async {
        await Task {
            let graph = Probe()
            graph.cancelAt = limit
            let answer: Int? = try? graph.withTaskCancellation { view in
                if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                let count = index.build(view.memoized())
                #expect(count == 0)
                return count
            }
            #expect(answer == nil)
            #expect(graph.lists == (limit == 0 ? 0 : 1))
            #expect(graph.rows == (limit == 0 ? [] : [0]))
            #expect(graph.reads == limit)
        }.value
    }

    @Test(arguments: Index.allCases)
    func anEdgeThatCancelsFromNextIsNeverResolved(_ index: Index) async {
        await Task {
            let graph = Probe()
            graph.cancelInIterator = true
            let answer = try? graph.withTaskCancellation { index.build($0) }
            #expect(answer == nil)
            #expect(graph.rows == [0])
            #expect(graph.reads == 2)
        }.value
    }

    @Test(arguments: Index.allCases)
    func ordinaryIndexesFinishInCancelledTasks(_ index: Index) async {
        await Task {
            let graph = Probe()
            withUnsafeCurrentTask { $0?.cancel() }
            let count = index.build(graph.memoized())
            #expect(count == (index == .snapshot ? 33 * 32 : 33))
            #expect(graph.rows == Array(0 ... 32))
            #expect(graph.reads == 33 * 32)
        }.value
    }
}

extension IncidenceCancellationTests {
    enum Query: CaseIterable, Sendable {
        case predecessors, reversedSuccessors, successors, neighbors, adjacency
    }

    @Test(arguments: Query.allCases)
    func stopResolvingBufferedEndpoints(_ query: Query) async {
        await Task {
            let graph = Probe()
            graph.cancelAt = .max
            var values: [Int] = []
            let result: Void? = try? graph.withTaskCancellation { view in
                let indexed = view.indexingIncomingEdges()
                graph.reads = 0
                graph.rows = []
                graph.cancelAt = 3
                switch query {
                    case .predecessors: values = Array(indexed.predecessors(of: 1))
                    case .reversedSuccessors: values = Array(indexed.reversed().successors(of: 1))
                    case .successors: values = Array(view.memoized().successors(of: 0))
                    case .neighbors: values = Array(indexed.memoized().weakNeighbors(of: 0))
                    case .adjacency: values = view.memoized().adjacentVertices(of: 0)
                }
            }
            #expect(result == nil)
            #expect(graph.reads == 3)
            switch query {
                case .predecessors, .reversedSuccessors: #expect(values == [0, 1])
                case .successors: #expect(values == [1, 2])
                case .neighbors, .adjacency: #expect(values.isEmpty)
            }
        }.value
    }

    @Test func aSavedPredecessorRowChecksCancellationBetweenReads() async {
        await Task {
            let graph = Probe()
            graph.cancelAt = .max
            let result: Void? = try? graph.withTaskCancellation { view in
                let indexed = view.indexingIncomingEdges()
                graph.reads = 0
                let row = indexed.predecessors(of: 1)
                #expect(graph.reads == 0)
                var first = row.makeIterator()
                var second = row.makeIterator()
                #expect(first.next() == 0)
                #expect(first.next() == 1)
                #expect(second.next() == 0)
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(first.next() == nil)
                #expect(second.next() == nil)
                #expect(graph.reads == 3)
            }
            #expect(result == nil)
            #expect(Array(graph.successors(of: 0)) == Array(1 ... 32))
        }.value
    }
}

extension IncidenceCancellationTests {
    private struct Rows: BidirectionalGraph, AdjacencyGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        private func row() -> some Sequence<Int> {
            (1 ... 8).lazy.map { value in
                if value == 3 { withUnsafeCurrentTask { $0?.cancel() } }
                return value
            }
        }

        func outgoingEdges(of vertex: Int) -> some Sequence<Int> { row() }
        func incomingEdges(of vertex: Int) -> some Sequence<Int> { row() }
        func adjacentVertices(of vertex: Int) -> some Sequence<Int> { row() }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 0 }
        func inDegree(of vertex: Int) -> Int { 8 }
        func outDegree(of vertex: Int) -> Int { 8 }
    }

    enum Row: CaseIterable, Sendable {
        case incoming, outgoing, adjacent
    }

    @Test(arguments: Row.allCases, [0, 1])
    func interruptedMemoizedRowsReturnNoPartialCollection(_ row: Row, capacity: Int) async {
        await Task {
            let result: Void? = try? Rows().withTaskCancellation { view in
                let graph = view.memoized(capacity: capacity)
                let values: [Int]
                switch row {
                    case .incoming: values = graph.incomingEdges(of: 0)
                    case .outgoing: values = graph.outgoingEdges(of: 0)
                    case .adjacent: values = graph.adjacentVertices(of: 0)
                }
                #expect(values.isEmpty)
            }
            #expect(result == nil)
            #expect(Rows().memoized(capacity: capacity).outgoingEdges(of: 0) == Array(1 ... 8))
        }.value
    }

    private struct MissingEndpoints: BidirectionalGraph, VertexListGraph {
        typealias VertexDescriptor = Int?
        typealias EdgeDescriptor = Int

        func vertices() -> [Int?] { [nil] }
        func outgoingEdges(of vertex: Int?) -> [Int] { [0, 1, 2] }
        func incomingEdges(of vertex: Int?) -> [Int] { [2, 1, 0] }
        func source(of edge: Int) -> Int?? { edge == 1 ? nil : .some(nil) }
        func destination(of edge: Int) -> Int?? { source(of: edge) }
    }

    @Test func aMissingEndpointDiffersFromAnOptionalVertex() {
        let graph = MissingEndpoints()
        let index = graph.indexingIncomingEdges()
        #expect(index.incomingEdges(of: nil) == [0, 2])
        #expect(Array(graph.successors(of: nil)) == [nil, nil])
        #expect(Array(graph.predecessors(of: nil)) == [nil, nil])
        let visible = graph.filterEdges { _ in true }
        #expect(Array(visible.successors(of: nil)) == [nil, nil])
        #expect(Array(visible.predecessors(of: nil)) == [nil, nil])
        let chained = visible.filterEdges { _ in true }
        #expect(Array(chained.successors(of: nil)) == [nil, nil])
        #expect(Array(chained.predecessors(of: nil)) == [nil, nil])
        #expect(graph.snapshot().edgeCount == 2)
        #expect(graph.weakNeighborIndex()[nil] == [nil])
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension IncidenceCancellationTests {
        enum ExpansionStop: CaseIterable, Sendable {
            case beforeIteration, destination, accepted, rejected
        }

        @Test(arguments: ExpansionStop.allCases, [false, true])
        func expansionStopsAtTheInterruptedStep(_ stop: ExpansionStop, buffered: Bool) async {
            await Task {
                let graph = Probe()
                graph.cancelAt = stop == .destination ? 3 : .max
                var calls: [Int] = []
                var steps: [Int] = []
                func consume<G: IncidenceGraph>(_ base: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == SimpleEdge<Int> {
                    let expanded = base.expanded(initialState: 0) { state, edge in
                        calls.append(edge.destination)
                        if edge.destination == 3 && (stop == .accepted || stop == .rejected) {
                            withUnsafeCurrentTask { $0?.cancel() }
                            if stop == .rejected { return nil }
                        }
                        return state + 1
                    }
                    let row = expanded.outgoingEdges(of: expanded.start(at: 0))
                    #expect(graph.reads == 0)
                    if stop == .beforeIteration { withUnsafeCurrentTask { $0?.cancel() } }
                    steps = row.map(\.destination.vertex)
                }
                let result: Void? = try? graph.withTaskCancellation { view in
                    if buffered { consume(view.memoized()) } else { consume(view) }
                }
                #expect(result == nil)
                #expect(graph.rows == [0])
                #expect(graph.reads == (stop == .beforeIteration ? 0 : 3))
                #expect(steps == (stop == .beforeIteration ? [] : [1, 2]))
                switch stop {
                    case .beforeIteration: #expect(calls.isEmpty)
                    case .destination: #expect(calls == [1, 2])
                    case .accepted, .rejected: #expect(calls == [1, 2, 3])
                }
            }.value
        }

        @Test func expansionDiscardsAnEdgeInterruptedByItsBaseIterator() async {
            await Task {
                let graph = Probe()
                graph.cancelInIterator = true
                var calls: [Int] = []
                let result: Void? = try? graph.withTaskCancellation { view in
                    let expanded = view.expanded(initialState: 0) { state, edge in
                        calls.append(edge.destination)
                        return state + 1
                    }
                    let row = expanded.outgoingEdges(of: expanded.start(at: 0))
                    #expect(row.map(\.destination.vertex) == [1, 2])
                }
                #expect(result == nil)
                #expect(calls == [1, 2])
                #expect(graph.reads == 2)
            }.value
        }

        @Test func ordinaryExpansionKeepsIndependentCursorsInACancelledTask() async {
            await Task {
                let graph = Probe()
                withUnsafeCurrentTask { $0?.cancel() }
                let expanded = graph.memoized().expanded(initialState: 0) { state, edge in
                    edge.destination.isMultiple(of: 2) ? state + 1 : nil
                }
                let row = expanded.outgoingEdges(of: expanded.start(at: 0))
                var first = row.makeIterator()
                var second = row.makeIterator()
                #expect(first.next()?.destination.vertex == 2)
                #expect(first.next()?.destination.vertex == 4)
                #expect(second.next()?.destination.vertex == 2)
                #expect(graph.reads == 6)
            }.value
        }
    }

    extension IncidenceCancellationTests {
        enum ExpansionInput: CaseIterable, Sendable {
            case filtered, expanded
        }

        @Test(arguments: ExpansionInput.allCases, [false, true])
        func composedExpansionStopsAtEitherLayer(_ input: ExpansionInput, cancelInside: Bool) async {
            await Task {
                let graph = Probe()
                graph.cancelAt = .max
                var outerCalls: [Int] = []
                var steps: [Int] = []
                func interrupt(_ vertex: Int, inside: Bool) {
                    if vertex == 3 && inside == cancelInside { withUnsafeCurrentTask { $0?.cancel() } }
                }
                func consume<G: IncidenceGraph>(_ base: G, from vertex: G.VertexDescriptor, target: @escaping (G.EdgeDescriptor) -> Int) {
                    let expanded = base.expanded(initialState: 0) { _, edge in
                        let next = target(edge)
                        outerCalls.append(next)
                        interrupt(next, inside: false)
                        return next
                    }
                    steps = expanded.outgoingEdges(of: expanded.start(at: vertex)).map(\.destination.state)
                }

                let result: Void? = try? graph.withTaskCancellation { view in
                    switch input {
                        case .filtered:
                            let filtered = view.filterVertices { vertex in
                                interrupt(vertex, inside: true)
                                return true
                            }
                            consume(filtered, from: 0) { $0.destination }
                        case .expanded:
                            let inner = view.expanded(initialState: 0) { state, edge in
                                interrupt(edge.destination, inside: true)
                                return state + 1
                            }
                            consume(inner, from: inner.start(at: 0)) { $0.edge.destination }
                    }
                }
                #expect(result == nil)
                #expect(outerCalls == (cancelInside ? [1, 2] : [1, 2, 3]))
                #expect(steps == [1, 2])
                #expect(graph.rows == [0])
            }.value
        }
    }
#endif

extension IncidenceCancellationTests {
    enum Direction: CaseIterable, Sendable {
        case direct, buffered, predecessors, reversed, filtered
    }

    @MainActor
    @Test(arguments: Direction.allCases, [false, true])
    func interruptedIncidencesStayFinished(_ direction: Direction, duringLookup: Bool) async throws {
        let graph = Probe()
        graph.cancelAt = .max
        let view = try graph.withTaskCancellation { $0 }

        func check<S: Sequence>(_ values: S, first: Int) async where S.Element == Int {
            graph.reads = 0
            graph.cancelAt = duringLookup ? 2 : .max
            // Share the same cursor across the cancelled and uncancelled tasks.
            let iterator = AnyIterator(values.makeIterator())
            #expect(iterator.next() == first)
            await Task { @MainActor in
                if !duringLookup { withUnsafeCurrentTask { $0?.cancel() } }
                #expect(iterator.next() == nil)
                #expect(Task.isCancelled)
            }.value
            #expect(graph.reads == (duringLookup ? 2 : 1))
            graph.cancelAt = .max
            let before = graph.reads
            #expect(iterator.next() == nil)
            #expect(graph.reads == before)
            #expect(Array(values.prefix(2)) == [first, first + 1])
        }

        switch direction {
            case .direct: await check(view.successors(of: 0), first: 1)
            case .filtered: await check(view.filterEdges { _ in true }.successors(of: 0), first: 1)
            case .buffered: await check(view.memoized().successors(of: 0), first: 1)
            case .predecessors: await check(view.indexingIncomingEdges().predecessors(of: 1), first: 0)
            case .reversed: await check(view.indexingIncomingEdges().reversed().successors(of: 1), first: 0)
        }
    }
}
