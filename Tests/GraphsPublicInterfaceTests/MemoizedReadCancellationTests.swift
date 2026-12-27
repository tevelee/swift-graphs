import Graphs
import Testing

struct MemoizedReadCancellationTests {
    @MainActor
    @Test(arguments: [false, true], [false, true])
    func cancellingAnEndpointStopsTheCachedFilter(destination: Bool, nested: Bool) async throws {
        let input = ArrayRowTests.Input(edges: [(0, 1)])
        var visited: [Int] = []
        var interrupt = false
        let cached = input.filterVertices { vertex in
            visited.append(vertex)
            if interrupt && vertex == 0 { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }.memoized(capacity: 1)
        #expect(cached.outgoingEdges(of: 0) == [0])
        let checked = try cached.withTaskCancellation { $0 }
        let outer = try cached.filterEdges { _ in true }.withTaskCancellation { $0 }
        func read() -> Int? {
            if nested { return destination ? outer.destination(of: 0) : outer.source(of: 0) }
            return destination ? checked.destination(of: 0) : checked.source(of: 0)
        }

        visited = []
        interrupt = true
        await Task { @MainActor in
            #expect(read() == nil)
            #expect(Task.isCancelled)
            #expect(visited == [0])
        }.value
        interrupt = false
        visited = []
        #expect(read() == (destination ? 1 : 0))
        #expect(visited == [0, 1])
        #expect(Array(checked.outgoingEdges(of: 0)) == [0])
        #expect(!input.reopened)
    }

    @MainActor
    @Test(arguments: [false, true], [false, true])
    func cancellingAnExistingFilterLeavesItsRowForRetry(incoming: Bool, count: Bool) async throws {
        let input = ArrayRowTests.Input(edges: [(0, 0), (0, 0), (0, 0), (0, 0)])
        var visited: [Int] = []
        let graph = input.filterEdges { edge in
            visited.append(edge)
            if visited == [0, 1] { withUnsafeCurrentTask { $0?.cancel() } }
            return edge.isMultiple(of: 2)
        }.memoized(capacity: 1)
        let view = try graph.withTaskCancellation { $0 }
        await Task { @MainActor in
            if count {
                let degree = incoming ? view.inDegree(of: 0) : view.outDegree(of: 0)
                #expect(degree == 0)
            } else if incoming {
                #expect(Array(view.incomingEdges(of: 0)).isEmpty)
            } else {
                #expect(Array(view.outgoingEdges(of: 0)).isEmpty)
            }
            #expect(Task.isCancelled)
            #expect(visited == [0, 1])
            // The original graph remains usable even by the cancelled task.
            let retry = incoming ? view.base.incomingEdges(of: 0) : view.base.outgoingEdges(of: 0)
            #expect(retry == [0, 2])
        }.value
        visited.removeAll()
        let cached = incoming ? Array(view.incomingEdges(of: 0)) : Array(view.outgoingEdges(of: 0))
        #expect(cached == [0, 2])
        #expect(visited.isEmpty)
        #expect(!input.reopened)
    }

    @MainActor
    @Test func aReversedSortResumesWithoutReopeningTheSource() async throws {
        let input = ArrayRowTests.Input(edges: [(0, 1), (0, 2), (0, 1), (0, 2)])
        var comparisons = 0
        let graph = input.orderingOutgoingEdges { left, right in
            comparisons += 1
            if comparisons == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            return left > right
        }.memoized()
        let view = try graph.reversed().withTaskCancellation { $0 }
        await Task { @MainActor in
            #expect(Array(view.incomingEdges(of: 0)).isEmpty)
            #expect(Task.isCancelled)
        }.value
        #expect(comparisons == 1)
        #expect(graph.outgoingEdges(of: 0) == [3, 2, 1, 0])
        let completed = comparisons
        #expect(Array(view.incomingEdges(of: 0)) == [3, 2, 1, 0])
        #expect(comparisons == completed)
        #expect(!input.reopened)
    }

    @MainActor
    @Test(arguments: [false, true])
    func aNeighborQueryAndTraversalResumeTheSameSort(neighborsFirst: Bool) async throws {
        let input = ArrayRowTests.Input(edges: [(0, 1), (0, 2), (0, 2)])
        var interrupt = true
        let graph = input.orderingOutgoingEdges { left, right in
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            return left > right
        }.memoized()
        let view = try graph.withTaskCancellation { $0 }
        await Task { @MainActor in
            if neighborsFirst {
                #expect(Array(view.adjacentVertices(of: 0)).isEmpty)
            } else {
                #expect(Array(view.outgoingEdges(of: 0)).isEmpty)
            }
            #expect(Task.isCancelled)
        }.value
        interrupt = false
        #expect(graph.adjacentVertices(of: 0) == [2, 2, 1])
        #expect(graph.outgoingEdges(of: 0) == [2, 1, 0])
        #expect(!input.reopened)
    }
}
