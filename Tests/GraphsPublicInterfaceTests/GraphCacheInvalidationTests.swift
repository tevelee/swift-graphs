import Graphs
import Testing

struct GraphCacheInvalidationTests {
    private static let capacities: [Int?] = [nil, 1, 3]

    private final class Chain: BinaryIncidenceGraph, BidirectionalGraph, AdjacencyGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        var reads: [Int] = []
        var onRead: (() -> Void)?

        private func read(_ vertex: Int) -> Int {
            reads.append(vertex)
            onRead?()
            return vertex
        }

        func outgoingEdges(of vertex: Int) -> [Int] { [read(vertex)] }
        func incomingEdges(of vertex: Int) -> [Int] { [read(vertex) - 1] }
        func adjacentVertices(of vertex: Int) -> [Int] { [read(vertex) + 1] }
        func leftEdge(of vertex: Int) -> Int? { nil }
        func rightEdge(of vertex: Int) -> Int? { read(vertex) }
        func source(of edge: Int) -> Int? { edge }
        func destination(of edge: Int) -> Int? { edge + 1 }
    }

    @MainActor
    @Test(arguments: capacities)
    func warmRowsConsultTheReadingTask(capacity: Int?) async throws {
        let base = Chain()
        let plain = capacity.map { base.memoized(capacity: $0) } ?? base.memoized()
        let checked = try base.withTaskCancellation { graph in
            capacity.map { graph.memoized(capacity: $0) } ?? graph.memoized()
        }

        func check<G: BinaryIncidenceGraph & BidirectionalGraph & AdjacencyGraph>(
            _ graph: MemoizedGraph<G>,
            stopped: Bool
        ) where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            #expect(graph.outgoingEdges(of: 1) == (stopped ? [] : [1]))
            #expect(graph.incomingEdges(of: 1) == (stopped ? [] : [0]))
            #expect(graph.adjacentVertices(of: 1) == (stopped ? [] : [2]))
            #expect(graph.rightEdge(of: 1) == (stopped ? nil : 1))
        }

        check(plain, stopped: false)
        check(checked, stopped: false)
        let reads = base.reads
        await Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            check(plain, stopped: false)
            check(checked, stopped: true)
        }.value
        check(checked, stopped: false)
        #expect(base.reads == reads)
    }

    enum Row: CaseIterable, Sendable {
        case outgoing, incoming, adjacent, binary
    }

    @Test(arguments: Row.allCases, capacities)
    func invalidationThroughACopyAlsoDropsPendingRows(_ row: Row, capacity: Int?) {
        let base = Chain()
        let graph = capacity.map { base.memoized(capacity: $0) } ?? base.memoized()
        let copy = graph
        func read(_ vertex: Int) {
            switch row {
                case .outgoing: #expect(graph.outgoingEdges(of: vertex) == [vertex])
                case .incoming: #expect(graph.incomingEdges(of: vertex) == [vertex - 1])
                case .adjacent: #expect(graph.adjacentVertices(of: vertex) == [vertex + 1])
                case .binary: #expect(graph.rightEdge(of: vertex) == vertex)
            }
        }
        base.onRead = {
            base.onRead = nil
            copy.invalidate()
            read(2)
        }
        read(1)
        read(2)
        read(1)
        read(1)
        #expect(base.reads == [1, 2, 1])
    }
}

extension GraphCacheInvalidationTests {
    @Test func repeatableRowsNeedNoRetainedProjection() throws {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 1)
        }
        var reads = 0
        let input = graph.filterEdges { _ in
            reads += 1
            return true
        }
        try input.undirected().reversed().withTaskCancellation { base in
            let filtered = base.filterEdges { $0.flipped }.memoized(capacity: 1)
            #expect(filtered.outDegree(of: 1) == 1)
            #expect(filtered.inDegree(of: 1) == 1)
            #expect(reads == 4)
            #expect(filtered.inDegree(of: 1) == 1)
            #expect(reads == 4)
        }
    }

    @Test func arrayResultsAloneCannotPromiseASecondRead() throws {
        let input = Chain()
        try input.undirected().reversed().withTaskCancellation { base in
            let filtered = base.filterEdges { $0.flipped }.memoized(capacity: 1)
            #expect(filtered.outDegree(of: 1) == 1)
            #expect(filtered.inDegree(of: 1) == 1)
            #expect(input.reads == [1, 1])
            #expect(filtered.inDegree(of: 1) == 1)
            #expect(input.reads.count == 2)
        }
    }

    @Test(arguments: [false, true])
    func projectedInputsExpireWithTheirVertex(invalidate: Bool) throws {
        let input = Chain()
        let cached = try input.withTaskCancellation { $0.undirected().filterEdges { $0.flipped }.memoized(capacity: 1) }
        #expect(cached.outgoingEdges(of: 1).map(\.base) == [0])
        if invalidate {
            cached.invalidate()
        } else {
            #expect(cached.outgoingEdges(of: 2).map(\.base) == [1])
        }
        #expect(cached.incomingEdges(of: 1).map(\.base) == [1])
        #expect(input.reads == (invalidate ? [1, 1, 1, 1] : [1, 1, 2, 2, 1, 1]))
    }

    @MainActor
    @Test func memoizedOppositeRetriesAfterAnInterruptedRead() async throws {
        let input = Chain()
        let cached = try input.undirected().withTaskCancellation { $0.memoized(capacity: 1) }
        input.onRead = { withUnsafeCurrentTask { $0?.cancel() } }
        await Task { @MainActor in
            #expect(cached.outgoingEdges(of: 1).isEmpty)
            #expect(cached.incomingEdges(of: 1).isEmpty)
        }.value
        #expect(input.reads == [1])
        input.onRead = nil
        let incoming = cached.incomingEdges(of: 1)
        #expect(incoming.map(\.base) == [1, 0])
        #expect(incoming.map(\.flipped) == [true, false])
        #expect(cached.outgoingEdges(of: 1).map(\.flipped) == [false, true])
        #expect(input.reads == [1, 1, 1])
        cached.invalidate()
        #expect(cached.outgoingEdges(of: 1).map(\.base) == [1, 0])
        #expect(input.reads == [1, 1, 1, 1, 1])
    }
}

extension GraphCacheInvalidationTests {
    @MainActor
    @Test func aCancelledSourceCannotLeaveAnEmptyIteratorForTheNextFilter() async throws {
        let input = Chain()
        let cached = try input.withTaskCancellation { graph in
            graph.undirected().filterEdges { _ in true }.memoized()
        }
        input.onRead = { withUnsafeCurrentTask { $0?.cancel() } }
        await Task { @MainActor in
            #expect(cached.outgoingEdges(of: 1).isEmpty)
        }.value
        #expect(input.reads == [1])
        input.onRead = nil
        #expect(cached.incomingEdges(of: 1).map(\.base) == [1, 0])
        #expect(cached.outgoingEdges(of: 1).map(\.base) == [1, 0])
        #expect(input.reads == [1, 1, 1])
    }

    enum Expiration: CaseIterable, Sendable {
        case duringRead, invalidate, evict, disabled
    }

    @MainActor
    @Test(arguments: Expiration.allCases)
    func interruptedInputExpiresWithItsEntry(_ expiration: Expiration) async throws {
        let input = Chain()
        var interrupt: (() -> Void)?
        let cached = try input.withTaskCancellation { graph in
            graph.undirected().filterEdges { _ in
                interrupt?()
                return true
            }.memoized(capacity: expiration == .disabled ? 0 : 1)
        }
        let copy = cached
        interrupt = {
            if expiration == .duringRead { copy.invalidate() }
            withUnsafeCurrentTask { $0?.cancel() }
        }
        await Task { @MainActor in
            #expect(cached.incomingEdges(of: 1).isEmpty)
        }.value
        interrupt = nil
        #expect(input.reads == [1])
        if expiration == .invalidate { copy.invalidate() }
        if expiration == .evict { #expect(copy.outDegree(of: 2) == 2) }
        #expect(cached.outgoingEdges(of: 1).map(\.base) == [1, 0])
        #expect(input.reads == (expiration == .evict ? [1, 2, 2, 1, 1] : [1, 1, 1]))
    }
}

extension GraphCacheInvalidationTests {
    private final class Indexed: IncidenceGraph, EdgeLookupGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var opened: [Int] = []
        var lookups = 0

        func outgoingEdges(of vertex: Int) -> [Int] {
            opened.append(vertex)
            return vertex == 0 ? [0, 1, 2] : []
        }

        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 3 : 0 }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 1 }
        func edge(from source: Int, to destination: Int) -> Int? {
            lookups += 1
            return source == 0 && destination == 1 ? 2 : nil
        }
    }

    @Test func customLookupKeepsItsOwnParallelEdgeChoice() {
        let input = Indexed()
        let cached = input.memoized()
        #expect(cached.edge(from: 0, to: 1) == 2)
        #expect(input.opened.isEmpty)
        #expect(cached.outgoingEdges(of: 0) == [0, 1, 2])
        #expect(cached.edge(from: 0, to: 1) == 2)
        #expect(input.lookups == 2)
        #expect(input.opened == [0])
    }

    @Test func lookupSharesTheLifetimeOfTheSortedRow() {
        let input = Indexed()
        let ordered = input.orderingOutgoingEdges(by: <)
        let graph = ordered.memoized(capacity: 2)
        let copy = graph
        #expect(graph.edge(from: 0, to: 1) == 0)
        _ = graph.outDegree(of: 1)
        #expect(copy.edge(from: 0, to: 1) == 0)
        _ = graph.outDegree(of: 2)
        #expect(graph.outgoingEdges(of: 0) == [0, 1, 2])
        _ = graph.outDegree(of: 1)
        #expect(input.opened == [0, 1, 2, 1])
        copy.invalidate()
        #expect(graph.edge(from: 0, to: 1) == 0)
        let disabled = ordered.memoized(capacity: 0)
        #expect(disabled.edge(from: 0, to: 1) == 0)
        #expect(disabled.edge(from: 0, to: 1) == 0)
        #expect(input.opened == [0, 1, 2, 1, 0, 0, 0])
        #expect(input.lookups == 0)
    }
}

extension GraphCacheInvalidationTests {
    @Test(arguments: Expiration.allCases)
    func lookupPrefixExpiresWithItsEntry(_ expiration: Expiration) throws {
        let input = Chain()
        let cached = try input.withTaskCancellation { graph in
            graph.undirected().filterEdges { _ in true }.memoized(capacity: expiration == .disabled ? 0 : 1)
        }
        let copy = cached
        if expiration == .duringRead { input.onRead = { copy.invalidate() } }
        #expect(cached.edge(from: 1, to: 2)?.base == 1)
        #expect(input.reads == [1])
        input.onRead = nil
        if expiration == .invalidate { copy.invalidate() }
        if expiration == .evict { #expect(copy.outDegree(of: 2) == 2) }
        #expect(cached.outgoingEdges(of: 1).map(\.base) == [1, 0])
        #expect(input.reads == (expiration == .evict ? [1, 2, 2, 1, 1] : [1, 1, 1]))
    }
}

extension GraphCacheInvalidationTests {
    @Test func repeatedLookupRefreshesItsVertexUntilInvalidation() throws {
        let input = Chain()
        let cached = try input.withTaskCancellation { graph in
            graph.undirected().filterEdges { _ in true }.memoized(capacity: 2)
        }
        let copy = cached
        for vertex in [1, 2, 1, 3, 1, 2] {
            #expect(copy.edge(from: vertex, to: vertex + 1)?.base == vertex)
        }
        #expect(input.reads == [1, 2, 3, 2])
        cached.invalidate()
        #expect(copy.edge(from: 2, to: 3)?.base == 2)
        #expect(input.reads == [1, 2, 3, 2, 2])
    }
}

extension GraphCacheInvalidationTests {
    @Test(arguments: Expiration.allCases)
    func completedLookupExpiresWithItsRow(_ expiration: Expiration) throws {
        let input = Chain()
        var onCheck: (() -> Void)?
        let graph = try input.withTaskCancellation { base in
            base.filterEdges { _ in
                onCheck?()
                return true
            }.memoized(capacity: expiration == .disabled ? 0 : 1)
        }
        let copy = graph
        #expect(graph.outgoingEdges(of: 1) == [1])
        if expiration == .duringRead { onCheck = { copy.invalidate() } }
        #expect(graph.edge(from: 1, to: 2) == 1)
        onCheck = nil
        if expiration == .invalidate { copy.invalidate() }
        if expiration == .evict { #expect(copy.outDegree(of: 2) == 1) }
        #expect(copy.edge(from: 1, to: 2) == 1)
        switch expiration {
            case .disabled: #expect(input.reads == [1, 1, 1])
            case .evict: #expect(input.reads == [1, 2, 1])
            case .invalidate, .duringRead: #expect(input.reads == [1, 1])
        }
    }
}

extension GraphCacheInvalidationTests {
    @MainActor
    @Test(arguments: Expiration.allCases)
    func interruptedIncomingCursorExpiresWithItsVertex(_ expiration: Expiration) async throws {
        let input = Chain()
        var interrupt: (() -> Void)?
        let cached = try input.withTaskCancellation { graph in
            graph.filterEdges { _ in
                interrupt?()
                return true
            }.memoized(capacity: expiration == .disabled ? 0 : 1)
        }
        let copy = cached
        interrupt = {
            if expiration == .duringRead { copy.invalidate() }
            withUnsafeCurrentTask { $0?.cancel() }
        }
        await Task { @MainActor in
            #expect(cached.incomingEdges(of: 1).isEmpty)
        }.value
        interrupt = nil
        #expect(input.reads == [1])
        if expiration == .invalidate { copy.invalidate() }
        if expiration == .evict { #expect(copy.outDegree(of: 2) == 1) }
        #expect(cached.incomingEdges(of: 1) == [0])
        #expect(input.reads == (expiration == .evict ? [1, 2, 1] : [1, 1]))
    }
}

extension GraphCacheInvalidationTests {
    @MainActor
    @Test func aRetriedOuterRowCannotRefillAnInvalidatedInnerCache() async throws {
        let base = Chain()
        var interrupt = true
        let inner = try base.withTaskCancellation { graph in
            graph.filterEdges { _ in
                if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }.memoized(capacity: 1)
        }
        let outer = inner.memoized()
        await Task { @MainActor in
            #expect(outer.incomingEdges(of: 1).isEmpty)
            #expect(Task.isCancelled)
        }.value
        interrupt = false
        inner.invalidate()
        #expect(inner.incomingEdges(of: 2) == [1])
        #expect(outer.incomingEdges(of: 1) == [0])
        #expect(inner.incomingEdges(of: 2) == [1])
        #expect(base.reads == [1, 2])
        #expect(inner.incomingEdges(of: 1) == [0])
        #expect(base.reads == [1, 2, 1])
    }
}

extension GraphCacheInvalidationTests {
    private final class Edge {
        let vertex: Int
        init(_ vertex: Int) { self.vertex = vertex }

        var onRelease: (() -> Void)?
        deinit { onRelease?() }
    }

    private struct Loop: BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Edge

        func outgoingEdges(of vertex: Int) -> [Edge] { [Edge(vertex)] }
        func incomingEdges(of vertex: Int) -> [Edge] { [Edge(vertex)] }
        func source(of edge: Edge) -> Int? { edge.vertex }
        func destination(of edge: Edge) -> Int? { edge.vertex }
    }

    @Test(arguments: capacities)
    func releasingAnOutgoingEdgeSeesFreshIncomingEdges(capacity: Int?) {
        let base = Loop()
        let graph = capacity.map { base.memoized(capacity: $0) } ?? base.memoized()
        let old = graph.incomingEdges(of: 1)[0]
        var replacement: Edge?
        graph.outgoingEdges(of: 1)[0].onRelease = {
            replacement = graph.incomingEdges(of: 1)[0]
        }

        graph.invalidate()

        #expect(replacement !== old)
        #expect(graph.incomingEdges(of: 1)[0] === replacement)
    }

    @Test(arguments: [false, true], [false, true])
    func releasingAnEdgeCanReadASurvivingRow(incoming: Bool, paired: Bool) {
        let graph = Loop().memoized(capacity: 2)
        func edge(_ vertex: Int) -> Edge {
            incoming ? graph.incomingEdges(of: vertex)[0] : graph.outgoingEdges(of: vertex)[0]
        }

        var observed: Edge?
        edge(1).onRelease = { observed = edge(2) }
        if paired {
            if incoming { _ = graph.outgoingEdges(of: 1) } else { _ = graph.incomingEdges(of: 1) }
        }
        let survivor = edge(2)
        _ = edge(3)

        #expect(observed === survivor)
        #expect(edge(2) === survivor)
    }

    @Test(arguments: [1, 2, 3])
    func evictingAVertexReleasesItsRowsTogether(capacity: Int) {
        let graph = Loop().memoized(capacity: capacity)
        let old = graph.incomingEdges(of: 1)[0]
        var observed: Edge?
        graph.outgoingEdges(of: 1)[0].onRelease = {
            observed = graph.incomingEdges(of: 1)[0]
        }

        let residents = (2 ... capacity + 1).map { graph.outgoingEdges(of: $0)[0] }

        #expect(observed != nil)
        #expect(observed !== old)
        for edge in residents {
            #expect(graph.outgoingEdges(of: edge.vertex)[0] === edge)
        }
        #expect(graph.incomingEdges(of: 1)[0] !== old)
    }
}

extension GraphCacheInvalidationTests {
    private final class Vertex: Hashable {
        let id: Int
        var onRelease: (() -> Void)?

        init(_ id: Int) { self.id = id }
        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
        deinit { onRelease?() }
    }

    @Test(arguments: [1, 2, 3])
    func releasingAnEvictedKeyCannotDisplaceAnotherResident(capacity: Int) {
        var reads: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Vertex) -> [Vertex] in
            reads.append(vertex.id)
            return []
        }.memoized(capacity: capacity)

        do {
            let first = Vertex(1)
            first.onRelease = { _ = graph.outgoingEdges(of: Vertex(1)) }
            _ = graph.outgoingEdges(of: first)
        }
        let residents = (2 ... capacity + 1).map(Vertex.init)
        for vertex in residents { _ = graph.outgoingEdges(of: vertex) }
        for vertex in residents { _ = graph.outgoingEdges(of: vertex) }
        #expect(reads == [1] + residents.map(\.id) + [1])
    }
}
