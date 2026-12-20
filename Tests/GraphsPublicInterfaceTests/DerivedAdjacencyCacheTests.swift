import Graphs
import Testing

struct DerivedAdjacencyCacheTests {
    final class Input: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var order = [0, 1, 2, 3]
        var singlePass = false
        var missingDestination: Int?
        var rows: [Int] = []
        var destinations: [Int] = []
        var onDestination: (() -> Void)?

        func outgoingEdges(of vertex: Int) -> [Int] {
            defer { rows.append(vertex) }
            if singlePass && rows.contains(vertex) { return [] }
            return vertex == 0 ? order : []
        }
        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 4 : 0 }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? {
            destinations.append(edge)
            onDestination?()
            return edge == missingDestination ? nil : [2, 1, 2, 0][edge]
        }
    }

    @Test(arguments: [nil, 0, 1, 2] as [Int?])
    func repeatedQueriesShareResolvedEndpoints(capacity: Int?) {
        let base = Input()
        let graph = capacity.map { base.memoized(capacity: $0) } ?? base.memoized()
        let copy = graph
        let edges = [0, 1, 2, 3]
        #expect(graph.outgoingEdges(of: 0) == edges)
        #expect(base.destinations.isEmpty)
        #expect(copy.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(base.rows.count == (capacity == 0 ? 3 : 1))
        #expect(base.destinations == (capacity == 0 ? edges + edges : edges))
        copy.invalidate()
        base.destinations = []
        #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(base.destinations == edges)
    }

    @Test(arguments: [true, false], [true, false])
    func aRetainedRowOutlivesTheInnerCache(neighborsFirst: Bool, invalidate: Bool) {
        let input = Input()
        input.singlePass = true
        let inner = input.memoized(capacity: 1)
        let graph = inner.memoized(capacity: 2)
        if neighborsFirst {
            #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        } else {
            #expect(graph.outgoingEdges(of: 0) == [0, 1, 2, 3])
        }
        if invalidate { inner.invalidate() } else { _ = inner.outDegree(of: 1) }
        #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(graph.outgoingEdges(of: 0) == [0, 1, 2, 3])
        #expect(input.rows == (invalidate ? [0] : [0, 1]))
        #expect(input.destinations == [0, 1, 2, 3])
    }

    @Test(arguments: [1, 2], [false, true])
    func checkingTheRetainedRowCanInvalidateItsProjection(capacity: Int, reload: Bool) {
        final class Input: IncidenceGraph {
            struct Key: Hashable {
                let id: Int
                let input: Input

                static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
                func hash(into hasher: inout Hasher) {
                    input.onHash?()
                    hasher.combine(id)
                }
            }

            typealias VertexDescriptor = Key
            typealias EdgeDescriptor = Key
            var onHash: (() -> Void)?
            var afterDestination: (() -> Void)?
            var reads: [Int] = []
            var reverse = false
            var reloadOrder = false

            func outgoingEdges(of vertex: Key) -> [Key] {
                reads.append(vertex.id)
                if reloadOrder, vertex.id == 1 {
                    return (reverse ? [3, 2] : [2, 3]).map { Key(id: $0, input: self) }
                }
                return [vertex]
            }
            func source(of edge: Key) -> Key? { edge }
            func destination(of edge: Key) -> Key? {
                if !reloadOrder || edge.id == 3 {
                    onHash = afterDestination
                    afterDestination = nil
                }
                return edge
            }
        }

        let input = Input()
        let graph = input.memoized(capacity: capacity)
        let first = Input.Key(id: 1, input: input)
        let replacement = Input.Key(id: 2, input: input)
        if reload {
            input.reloadOrder = true
            input.afterDestination = {
                input.onHash = nil
                for id in 2 ... (capacity + 1) {
                    _ = graph.outDegree(of: Input.Key(id: id, input: input))
                }
                input.reverse = true
                _ = graph.outDegree(of: first)
            }
            #expect(graph.adjacentVertices(of: first).map(\.id) == [2, 3])
            #expect(graph.outgoingEdges(of: first).map(\.id) == [3, 2])
            #expect(graph.adjacentVertices(of: first).map(\.id) == [3, 2])
            return
        }
        input.afterDestination = {
            input.onHash = nil
            graph.invalidate()
            #expect(graph.outgoingEdges(of: replacement) == [replacement])
        }
        #expect(graph.adjacentVertices(of: first) == [first])
        #expect(input.reads == [1, 2])
        #expect(graph.outgoingEdges(of: replacement) == [replacement])
        #expect(graph.adjacentVertices(of: first) == [first])
        #expect(input.reads == [1, 2, 1])
    }

    private enum Label: VertexProperty { static let defaultValue = 0 }

    @Test(arguments: [false, true], [false, true])
    func aReloadedInnerRowCannotChangeTheOuterOrder(warm: Bool, invalidate: Bool) {
        let input = Input()
        let inner = input.memoized(capacity: 1)
        let outer = inner.withVertexProperty(for: Label.self) { vertex, _ in vertex }.memoized()
        #expect(outer.outgoingEdges(of: 0) == [0, 1, 2, 3])

        if invalidate { inner.invalidate() } else { _ = inner.outDegree(of: 1) }
        // The graph is unchanged. The producer lists the same incidences in a different order.
        input.order.reverse()
        #expect(inner.outgoingEdges(of: 0) == [3, 2, 1, 0])
        if warm { #expect(inner.adjacentVertices(of: 0) == [0, 2, 1, 2]) }

        #expect(outer.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(inner.adjacentVertices(of: 0) == [0, 2, 1, 2])
        #expect(outer.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(input.rows == (invalidate ? [0, 0] : [0, 1, 0]))
        #expect(input.destinations.count == 8)
    }

    @Test(arguments: [false, true])
    func evictionWhileResolvingCannotAttachNeighborsToAReplacementRow(refill: Bool) {
        let input = Input()
        let graph = input.memoized(capacity: 1)
        input.onDestination = {
            input.onDestination = nil
            _ = graph.outDegree(of: 1)
            input.order.reverse()
            if refill { _ = graph.outDegree(of: 0) }
        }
        #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        if !refill { #expect(graph.outDegree(of: 1) == 0) }
        #expect(graph.outgoingEdges(of: 0) == [3, 2, 1, 0])
        #expect(graph.adjacentVertices(of: 0) == [0, 2, 1, 2])
        #expect(input.rows == [0, 1, 0])
        #expect(input.destinations == [0, 1, 2, 3, 3, 2, 1, 0])
    }

    @Test(arguments: [true, false])
    func nestedCachesShareTheResolvedRowThroughProperties(warm: Bool) {
        let input = Input()
        input.singlePass = true
        let inner = input.memoized(capacity: 1)
        let graph = inner.withVertexProperty(for: Label.self) { vertex, _ in vertex }.memoized().memoized()
        if warm { #expect(inner.adjacentVertices(of: 0) == [2, 1, 2, 0]) }
        #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(inner.adjacentVertices(of: 0) == [2, 1, 2, 0])
        inner.invalidate()
        #expect(graph.outgoingEdges(of: 0) == [0, 1, 2, 3])
        #expect(input.rows == [0])
        #expect(input.destinations == [0, 1, 2, 3])
    }

    @Test func aCheckedViewReusesCompletedNeighborsForTheSameRow() throws {
        let input = Input()
        input.singlePass = true
        let inner = input.memoized(capacity: 1)
        #expect(inner.adjacentVertices(of: 0) == [2, 1, 2, 0])
        try inner.withTaskCancellation { checked in
            let outer = checked.memoized()
            #expect(outer.outgoingEdges(of: 0) == [0, 1, 2, 3])
            #expect(outer.adjacentVertices(of: 0) == [2, 1, 2, 0])
        }
        #expect(input.rows == [0])
        #expect(input.destinations == [0, 1, 2, 3])
    }

    @MainActor
    @Test(arguments: [false, true])
    func aCheckedProjectionStopsAtTheCancellingEndpoint(reload: Bool) async throws {
        let input = Input()
        input.singlePass = !reload
        let inner = input.memoized(capacity: 1)
        let graph = try inner.withTaskCancellation { $0.memoized() }
        input.onDestination = {
            input.onDestination = nil
            withUnsafeCurrentTask { $0?.cancel() }
        }
        await Task { @MainActor in
            #expect(graph.adjacentVertices(of: 0).isEmpty)
            #expect(Task.isCancelled)
        }.value
        #expect(input.destinations == [0])
        inner.invalidate()
        if reload {
            input.order.reverse()
            #expect(inner.adjacentVertices(of: 0) == [0, 2, 1, 2])
        }
        #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(input.rows == (reload ? [0, 0] : [0]))
        #expect(input.destinations == (reload ? [0, 3, 2, 1, 0, 0, 1, 2, 3] : [0, 0, 1, 2, 3]))
    }

    @Test(arguments: [false, true])
    func skippingMissingDestinationsPreservesTheOutgoingRow(checked: Bool) throws {
        let input = Input()
        input.singlePass = true
        input.missingDestination = 1
        let inner = input.memoized(capacity: 1)
        func check<G: IncidenceGraph>(_ base: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let graph = base.memoized()
            #expect(graph.outDegree(of: 0) == 4)
            inner.invalidate()
            #expect(graph.adjacentVertices(of: 0) == [2, 2, 0])
            #expect(graph.outgoingEdges(of: 0) == [0, 1, 2, 3])
            #expect(graph.adjacentVertices(of: 0) == [2, 2, 0])
        }
        if checked { try inner.withTaskCancellation { check($0) } } else { check(inner) }
        #expect(input.rows == [0])
        #expect(input.destinations == [0, 1, 2, 3])
    }

    @Test func resolvingRetainedEdgesRefreshesRecencyBeforeReadingEndpoints() {
        let input = Input()
        input.singlePass = true
        let inner = input.memoized(capacity: 2)
        let graph = inner.memoized()
        #expect(graph.outDegree(of: 0) == 4)
        #expect(inner.outDegree(of: 1) == 0)
        input.onDestination = {
            input.onDestination = nil
            _ = inner.outDegree(of: 2)
        }
        #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(inner.outgoingEdges(of: 0) == [0, 1, 2, 3])
        #expect(inner.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(input.rows == [0, 1, 2])
        #expect(input.destinations == [0, 1, 2, 3])
    }

    @Test func invalidatingBothCachesDuringProjectionKeepsTheReplacement() {
        let input = Input()
        let inner = input.memoized(capacity: 1)
        let graph = inner.memoized(capacity: 1)
        input.onDestination = {
            input.onDestination = nil
            inner.invalidate()
            graph.invalidate()
            _ = graph.adjacentVertices(of: 1)
        }
        #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(graph.outDegree(of: 1) == 0)
        #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(input.rows == [0, 1, 0])
        #expect(input.destinations.count == 8)
    }

    @Test func representationsShareOneEvictionOrder() {
        let input = Input()
        let graph = input.memoized(capacity: 2)
        _ = graph.adjacentVertices(of: 0)
        _ = graph.adjacentVertices(of: 1)
        _ = graph.adjacentVertices(of: 0)
        _ = graph.outgoingEdges(of: 2)
        _ = graph.adjacentVertices(of: 0)
        #expect(input.destinations.count == 4)
        _ = graph.outgoingEdges(of: 1)
        #expect(input.rows == [0, 1, 2, 1])
        _ = graph.outgoingEdges(of: 2)
        _ = graph.adjacentVertices(of: 0)
        #expect(input.destinations.count == 8)
    }

    @Test func invalidationDuringProjectionPreservesTheNewRow() {
        let input = Input()
        let graph = input.memoized(capacity: 1)
        input.onDestination = {
            input.onDestination = nil
            graph.invalidate()
            _ = graph.adjacentVertices(of: 1)
        }
        _ = graph.adjacentVertices(of: 0)
        _ = graph.adjacentVertices(of: 1)
        _ = graph.adjacentVertices(of: 0)
        #expect(input.rows == [0, 1, 0])
        #expect(input.destinations.count == 8)
    }
}
