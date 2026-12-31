import Graphs
import Testing

@Test func evictsWholeVerticesAndSharesInvalidation() {
    var reads: [Int] = []
    let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
        reads.append(v)
        return [v + 1]
    }.memoized(capacity: 2)
    let copy = graph
    for v in [1, 2, 1, 3, 2] { _ = graph.outDegree(of: v) }
    #expect(reads == [1, 2, 3, 2])
    copy.invalidate()
    #expect(graph.outDegree(of: 2) == 1 && reads.count == 5)
    let uncached = graph.base.memoized(capacity: 0)
    _ = uncached.outDegree(of: 1)
    _ = uncached.outDegree(of: 1)
    #expect(reads.count == 7)
}

struct CacheRecencyTests {
    private final class Counter {
        var hashes = 0
        var onHash: (() -> Void)?
        var onCompare: (() -> Void)?
    }

    private struct Key: Hashable {
        let id: Int
        let counter: Counter

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.counter.onCompare?()
            return lhs.id == rhs.id
        }
        func hash(into hasher: inout Hasher) {
            counter.hashes += 1
            counter.onHash?()
            hasher.combine(id)
        }
    }

    private final class Rows: BinaryIncidenceGraph, BidirectionalGraph, AdjacencyGraph {
        typealias VertexDescriptor = Key
        typealias EdgeDescriptor = Key
        var reads: [Int] = []

        func outgoingEdges(of vertex: Key) -> [Key] {
            reads.append(vertex.id)
            return [vertex]
        }
        func incomingEdges(of vertex: Key) -> [Key] { outgoingEdges(of: vertex) }
        func adjacentVertices(of vertex: Key) -> [Key] { outgoingEdges(of: vertex) }
        func leftEdge(of vertex: Key) -> Key? {
            reads.append(vertex.id)
            return vertex
        }
        func rightEdge(of vertex: Key) -> Key? { nil }
        func source(of edge: Key) -> Key? { edge }
        func destination(of edge: Key) -> Key? { edge }
    }

    enum Probe: CaseIterable, Sendable { case insertion, hash, comparison }

    @MainActor
    @Test(arguments: [1, 2, nil] as [Int?], Probe.allCases)
    func cancellingAKeyProbeDiscardsTheRowAndDegree(capacity: Int?, probe: Probe) async throws {
        let counter = Counter()
        let key = Key(id: 0, counter: counter)
        let rows = Rows()

        func check<G: BinaryIncidenceGraph & BidirectionalGraph & AdjacencyGraph>(
            _ graph: MemoizedGraph<G>,
            checked: Bool
        ) async where G.VertexDescriptor == Key, G.EdgeDescriptor == Key {
            let reads: [(String, () -> Int)] = [
                ("outgoingEdges", { graph.outgoingEdges(of: key).count }),
                ("incomingEdges", { graph.incomingEdges(of: key).count }),
                ("outDegree", { graph.outDegree(of: key) }),
                ("inDegree", { graph.inDegree(of: key) }),
                ("adjacentVertices", { graph.adjacentVertices(of: key).count }),
                ("leftEdge", { graph.leftEdge(of: key) == nil ? 0 : 1 }),
            ]
            for (name, read) in reads {
                graph.invalidate()
                rows.reads = []
                if probe != .insertion { #expect(read() == 1) }
                await Task { @MainActor in
                    func cancel() { withUnsafeCurrentTask { $0?.cancel() } }
                    if probe == .comparison { counter.onCompare = cancel } else { counter.onHash = cancel }
                    let value = read()
                    counter.onHash = nil
                    counter.onCompare = nil
                    #expect(Task.isCancelled)
                    #expect(value == (checked ? 0 : 1), "\(name), checked = \(checked)")
                }.value
                #expect(read() == 1)
                #expect(rows.reads == [0])
            }
        }

        let checked = try rows.withTaskCancellation { base in
            capacity.map { base.memoized(capacity: $0) } ?? base.memoized()
        }
        await check(checked, checked: true)
        await check(capacity.map { rows.memoized(capacity: $0) } ?? rows.memoized(), checked: false)
    }

    @Test func aNilVertexKeepsItsPlaceWhenTheSecondVertexArrives() {
        var reads: [Int?] = []
        let graph = LazyIncidenceGraph { (vertex: Int?) -> [Int?] in
            reads.append(vertex)
            return [vertex]
        }.memoized(capacity: 2)
        for key: Int? in [nil, nil, 1, nil, 2, nil, 1] {
            #expect(graph.outDegree(of: key) == 1)
        }
        #expect(reads == [nil, 1, 2, 1])
    }

    @Test(arguments: [1, 2])
    func comparingTheFirstTwoVerticesCanReplaceTheCache(capacity: Int) {
        let counter = Counter()
        let keys = (0 ... 2).map { Key(id: $0, counter: counter) }
        let rows = Rows()
        let graph = rows.memoized(capacity: capacity)
        #expect(graph.leftEdge(of: keys[0]) == keys[0])
        counter.onCompare = {
            counter.onCompare = nil
            graph.invalidate()
            #expect(graph.outgoingEdges(of: keys[2]) == [keys[2]])
        }
        // The incoming row and the binary row occupy separate dictionaries.
        let incoming = graph.incomingEdges(of: keys[1])
        #expect(counter.onCompare == nil)
        #expect(incoming == [keys[1]])
        #expect(graph.outgoingEdges(of: keys[2]) == [keys[2]])
        #expect(graph.incomingEdges(of: keys[1]) == [keys[1]])
        #expect(rows.reads == [0, 1, 2, 1])
    }

    @Test(arguments: [false, true], [false, true])
    func nestedReadsKeepBothRowsWhenAKeyReplacesTheInnerCache(warmIncoming: Bool, compare: Bool) {
        let counter = Counter()
        let query = Key(id: 0, counter: counter)
        let replacement = Key(id: 1, counter: counter)
        let rows = Rows()
        let inner = rows.undirected().filterEdges { _ in true }.memoized(capacity: 1)
        let outer = inner.memoized(capacity: 1)
        let queries: [() -> Key?] = [
            { outer.incomingEdges(of: query).first?.base },
            { outer.outgoingEdges(of: query).first?.base },
            { outer.edge(from: query, to: query)?.base },
        ]

        for read in queries {
            inner.invalidate()
            outer.invalidate()
            rows.reads = []
            if warmIncoming {
                _ = inner.incomingEdges(of: query)
            } else {
                _ = inner.outgoingEdges(of: query)
            }
            func replace() {
                counter.onHash = nil
                counter.onCompare = nil
                inner.invalidate()
                _ = inner.outgoingEdges(of: replacement)
            }
            if compare { counter.onCompare = replace } else { counter.onHash = replace }

            let result = read()
            #expect(counter.onHash == nil && counter.onCompare == nil)
            #expect(result == query)
            #expect(outer.incomingEdges(of: query).map(\.base) == [query, query])
            #expect(outer.outgoingEdges(of: query).map(\.base) == [query, query])
            #expect(inner.outgoingEdges(of: replacement).map(\.base) == [replacement, replacement])
            #expect(rows.reads == [0, 0, 1, 1])
        }
    }

    @MainActor
    @Test(arguments: [false, true])
    func retryCanInvalidateWhileFindingAnInterruptedRow(nested: Bool) async throws {
        let counter = Counter()
        let query = Key(id: 0, counter: counter)
        let replacement = Key(id: 1, counter: counter)
        let rows = Rows()
        var interrupt = true
        let inner = try rows.withTaskCancellation { base in
            base.filterEdges { _ in
                if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }.memoized(capacity: 1)
        }
        let outer = inner.memoized()
        await Task { @MainActor in
            #expect(inner.incomingEdges(of: query).isEmpty)
            #expect(Task.isCancelled)
        }.value
        interrupt = false
        counter.onHash = {
            counter.onHash = nil
            inner.invalidate()
            _ = inner.outgoingEdges(of: replacement)
        }
        let retry = nested ? outer.incomingEdges(of: query) : inner.incomingEdges(of: query)
        #expect(counter.onHash == nil)
        #expect(retry == [query])
        #expect(inner.outgoingEdges(of: replacement) == [replacement])
        #expect(rows.reads == [0, 1])
        #expect(inner.incomingEdges(of: query) == [query])
        #expect(rows.reads == [0, 1, 0])
    }

    @Test(arguments: [false, true], [false, true])
    func flippingARowCanInvalidateDuringTheOppositeProbe(incoming: Bool, hit: Bool) {
        let counter = Counter()
        let query = Key(id: 0, counter: counter)
        let warm = hit ? query : Key(id: 1, counter: counter)
        let replacement = Key(id: 2, counter: counter)
        let rows = Rows()
        let graph = rows.undirected().memoized(capacity: 1)
        let original = incoming ? graph.outgoingEdges(of: warm) : graph.incomingEdges(of: warm)
        counter.onHash = {
            counter.onHash = nil
            graph.invalidate()
            _ = graph.outgoingEdges(of: replacement)
        }
        let edges = incoming ? graph.incomingEdges(of: query) : graph.outgoingEdges(of: query)
        #expect(counter.onHash == nil)
        #expect(edges.map(\.base) == [query, query])
        #expect(edges.map(\.flipped) == original.map { !$0.flipped })
        #expect(graph.outgoingEdges(of: replacement).map(\.base) == [replacement, replacement])
        #expect(rows.reads == (hit ? [0, 0, 2, 2] : [1, 1, 2, 2, 0, 0]))
    }

    @Test(arguments: [1, 2, nil] as [Int?], [false, true])
    func aMissCannotRefillTheCacheAfterItsKeyInvalidatesIt(capacity: Int?, duringInsertion: Bool) {
        let counter = Counter()
        let keys = (0 ... 2).map { Key(id: $0, counter: counter) }
        let rows = Rows()
        let sorted = rows.orderingOutgoingEdges { $0.id < $1.id }
        let graph = capacity.map { rows.memoized(capacity: $0) } ?? rows.memoized()
        let ordered = capacity.map { sorted.memoized(capacity: $0) } ?? sorted.memoized()
        let reversed = capacity.map { sorted.reversed().memoized(capacity: $0) } ?? sorted.reversed().memoized()
        func invalidate() {
            graph.invalidate()
            ordered.invalidate()
            reversed.invalidate()
        }
        let queries: [(Key) -> Key?] = [
            { graph.outgoingEdges(of: $0).first },
            { graph.incomingEdges(of: $0).first },
            { graph.adjacentVertices(of: $0).first },
            { graph.leftEdge(of: $0) },
            { ordered.edge(from: $0, to: $0) },
            { reversed.edge(from: $0, to: $0) },
            { ordered.adjacentVertices(of: $0).first },
        ]
        for read in queries {
            invalidate()
            rows.reads = []
            #expect(read(keys[0]) == keys[0])
            counter.onHash = {
                // Wait for the base read to distinguish insertion from the
                // initial probe without assuming a particular hash count.
                if duringInsertion && rows.reads.last != 1 { return }
                counter.onHash = nil
                invalidate()
                #expect(read(keys[2]) == keys[2])
            }
            #expect(read(keys[1]) == keys[1])
            #expect(counter.onHash == nil)
            // The replacement survives even at capacity one. The interrupted
            // miss must be loaded again even when there was room for it.
            #expect(read(keys[2]) == keys[2])
            #expect(read(keys[1]) == keys[1])
            #expect(rows.reads == (duringInsertion ? [0, 1, 2, 1] : [0, 2, 1, 1]))
        }
    }

    @Test func aNestedReadDuringInsertionCannotOutliveItsEviction() {
        let counter = Counter()
        let keys = (0 ... 2).map { Key(id: $0, counter: counter) }
        let rows = Rows()
        let graph = rows.memoized(capacity: 1)
        #expect(graph.outgoingEdges(of: keys[0]) == [keys[0]])
        counter.onHash = {
            guard rows.reads.last == 1 else { return }
            counter.onHash = nil
            #expect(graph.outgoingEdges(of: keys[2]) == [keys[2]])
        }
        #expect(graph.outgoingEdges(of: keys[1]) == [keys[1]])
        #expect(counter.onHash == nil)
        #expect(graph.outgoingEdges(of: keys[2]) == [keys[2]])
        #expect(graph.outgoingEdges(of: keys[1]) == [keys[1]])
        #expect(rows.reads == [0, 1, 2, 2, 1])
    }

    @Test(arguments: [1, 2], [false, true])
    func aRowReadCanFinishWhenHashingItsKeyEvictsIt(hash: Int, invalidate: Bool) {
        let counter = Counter()
        let keys = (0 ... 2).map { Key(id: $0, counter: counter) }
        let rows = Rows()
        let graph = rows.memoized(capacity: 2)
        let queries: [(Key) -> Key?] = [
            { graph.outgoingEdges(of: $0).first },
            { graph.incomingEdges(of: $0).first },
            { graph.adjacentVertices(of: $0).first },
            { graph.leftEdge(of: $0) },
        ]
        for read in queries {
            graph.invalidate()
            rows.reads = []
            #expect(read(keys[0]) == keys[0])
            #expect(read(keys[1]) == keys[1])
            counter.hashes = 0
            counter.onHash = {
                guard counter.hashes == hash else { return }
                counter.onHash = nil
                if invalidate { graph.invalidate() }
                _ = read(keys[2])
            }
            #expect(read(keys[0]) == keys[0])
            #expect(counter.onHash == nil)
            #expect(read(keys[2]) == keys[2])
            #expect(read(keys[0]) == keys[0])
            #expect(rows.reads == [0, 1, 2, 0])
        }
    }

    @Test(arguments: [1, 2])
    func aSurvivingRowHitRefreshesRecencyAfterANestedMiss(hash: Int) {
        let counter = Counter()
        let keys = (0 ... 3).map { Key(id: $0, counter: counter) }
        var reads: [Int] = []
        let graph = LazyIncidenceGraph { (key: Key) in
            reads.append(key.id)
            return [key]
        }.memoized(capacity: 2)
        #expect(graph.outDegree(of: keys[0]) == 1)
        #expect(graph.outDegree(of: keys[1]) == 1)
        counter.hashes = 0
        counter.onHash = {
            guard counter.hashes == hash else { return }
            counter.onHash = nil
            _ = graph.outDegree(of: keys[2])
        }

        // Reading 2 evicts 0. Completing the hit on 1 makes 2 the next victim.
        #expect(graph.outDegree(of: keys[1]) == 1)
        #expect(graph.outDegree(of: keys[3]) == 1)
        #expect(graph.outDegree(of: keys[1]) == 1)
        #expect(reads == [0, 1, 2, 3])
    }

    @Test func hitsInsideTheRecencyOrderDoNotRehashThePrefix() {
        let counter = Counter()
        let keys = (0 ..< 1_024).map { Key(id: $0, counter: counter) }
        let map = ComputedPropertyMap { (key: Key) in key.id }.memoized(capacity: keys.count)
        let graph = LazyIncidenceGraph { (key: Key) in [key] }.memoized(capacity: keys.count)
        for key in keys {
            _ = map[key]
            _ = graph.outDegree(of: key)
        }
        // Keep hitting the same interior position as each key moves to the newest end.
        let requests = keys[128 ..< 160]
        counter.hashes = 0
        for key in requests { _ = map[key] }
        #expect(counter.hashes <= 16 * requests.count)
        counter.hashes = 0
        for key in requests { _ = graph.outDegree(of: key) }
        #expect(counter.hashes <= 16 * requests.count)
    }

    @Test func evictionsMatchLastReadTimesAcrossInvalidations() {
        for capacity in [0, 1, 2, 3, 8, 17] {
            var reads: [Int] = []
            let map = ComputedPropertyMap { (key: Int) -> Int? in
                reads.append(key)
                return key.isMultiple(of: 3) ? nil : key
            }.memoized(capacity: capacity)

            var lastRead: [Int: Int] = [:]
            var expected: [Int] = []
            for step in 0 ..< 1_024 {
                let key = (step * step + step / 7) % 23
                if step.isMultiple(of: 211) {
                    map.invalidate()
                    lastRead.removeAll()
                } else if step.isMultiple(of: 5) {
                    map.invalidate(key)
                    lastRead.removeValue(forKey: key)
                } else {
                    if lastRead[key] == nil { expected.append(key) }
                    lastRead[key] = step
                    if lastRead.count > capacity, let oldest = lastRead.min(by: { $0.value < $1.value }) {
                        lastRead.removeValue(forKey: oldest.key)
                    }
                    #expect(map[key] == (key.isMultiple(of: 3) ? nil : key))
                }
            }
            #expect(reads == expected, "capacity \(capacity)")
        }
    }

    @Test func everyRowForAVertexSharesOneEviction() {
        final class Chain: BinaryIncidenceGraph, BidirectionalGraph, AdjacencyGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var reads: [Int] = []

            func outgoingEdges(of vertex: Int) -> [Int] {
                reads.append(vertex)
                return [vertex]
            }

            func incomingEdges(of vertex: Int) -> [Int] {
                reads.append(vertex)
                return [vertex - 1]
            }

            func adjacentVertices(of vertex: Int) -> [Int] {
                reads.append(vertex)
                return [vertex + 1]
            }

            func leftEdge(of vertex: Int) -> Int? { nil }
            func rightEdge(of vertex: Int) -> Int? {
                reads.append(vertex)
                return vertex
            }

            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? { edge + 1 }
        }

        let chain = Chain()
        let graph = chain.memoized(capacity: 2)
        func read(_ vertex: Int) {
            #expect(graph.outgoingEdges(of: vertex) == [vertex])
            #expect(graph.incomingEdges(of: vertex) == [vertex - 1])
            #expect(graph.adjacentVertices(of: vertex) == [vertex + 1])
            #expect(graph.rightNeighbor(of: vertex) == vertex + 1)
        }

        read(1)
        read(2)
        #expect(graph.rightEdge(of: 1) == 1)
        _ = graph.outDegree(of: 3)
        read(1)
        read(2)
        #expect(chain.reads == [1, 1, 1, 1, 2, 2, 2, 2, 3, 2, 2, 2, 2])
    }

    @Test func evictionAndInvalidationReleaseKeysAndValues() {
        final class Token: Hashable {
            static func == (lhs: Token, rhs: Token) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
        }

        for capacity in [1, 3] {
            let map = ComputedPropertyMap { (_: Token) in Token() }.memoized(capacity: capacity)
            weak var oldKey: Token?
            weak var oldValue: Token?
            func prime() {
                let key = Token()
                oldKey = key
                oldValue = map[key]
            }
            prime()
            #expect(oldKey != nil && oldValue != nil)
            for _ in 0 ..< capacity { _ = map[Token()] }
            #expect(oldKey == nil && oldValue == nil)
            prime()
            if let key = oldKey { map.invalidate(key) }
            #expect(oldKey == nil && oldValue == nil)
            prime()
            map.invalidate()
            #expect(oldKey == nil && oldValue == nil)
        }
    }

    @Test func nilCanBeAnEvictedVertex() {
        for capacity in [1, 2] {
            var reads: [Int?] = []
            let graph = LazyIncidenceGraph { (vertex: Int?) -> [Int?] in
                reads.append(vertex)
                return [vertex]
            }.memoized(capacity: capacity)
            _ = graph.outDegree(of: nil)
            _ = graph.outDegree(of: nil)
            for vertex in 1 ... capacity { _ = graph.outDegree(of: vertex) }
            _ = graph.outDegree(of: nil)
            let evictingVertices = (1 ... capacity).map(Optional.some)
            #expect(reads == [nil] + evictingVertices + [nil])
        }
    }
}

extension CacheRecencyTests {
    @Test(arguments: [0, 1, 2, 5, 11])
    func nestedLookupsAndTraversalsEvictByLastAccess(capacity: Int) {
        var opened: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) in
            opened.append(vertex)
            return [vertex + 1, vertex + 2]
        }.filterVertices { _ in true }.memoized(capacity: capacity)

        var lastAccess: [Int: Int] = [:]
        var expected: [Int] = []
        for step in 0 ..< 512 {
            let vertex = (step * step + step / 7) % 11
            if step.isMultiple(of: 97) {
                graph.invalidate()
                lastAccess.removeAll()
            }
            if lastAccess[vertex] == nil { expected.append(vertex) }
            lastAccess[vertex] = step
            if lastAccess.count > capacity, let oldest = lastAccess.min(by: { $0.value < $1.value }) {
                lastAccess[oldest.key] = nil
            }

            // Each outer cache starts cold. Only the inner cache can serve a hit.
            switch step % 4 {
                case 0: #expect(graph.outDegree(of: vertex) == 2)
                case 1: #expect(graph.memoized().edge(from: vertex, to: vertex + 1) != nil)
                case 2: #expect(graph.edge(from: vertex, to: vertex + 2) != nil)
                default: #expect(graph.memoized().edge(from: vertex, to: vertex) == nil)
            }
        }
        #expect(opened == expected)
    }
}
