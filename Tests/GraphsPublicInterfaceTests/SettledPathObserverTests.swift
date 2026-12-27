import Graphs
import Testing

struct SettledPathObserverTests {
    @Test func discoveringTheSourceCannotStartASecondSearch() {
        var inspect: (() -> Void)?
        var discoveries: [Int] = []
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
        let paths = graph.search(
            from: 0,
            using: .bfs().observing(.vertexDiscovered) { vertex in
                discoveries.append(vertex)
                if discoveries.count == 1 { inspect?() }
            }
        ).settledPaths()
        var replies: [Int?] = []
        inspect = { [weak paths] in replies.append(paths?.distance(to: 2)) }

        #expect(paths.distance(to: 1) == 1)
        #expect(replies == [nil])
        #expect(!paths.hasReached(2))
        #expect(discoveries == [0, 1, 2])
        #expect(paths.distance(to: 3) == 3)
        #expect(discoveries == [0, 1, 2, 3])
    }

    @Test func observersCanInspectEarlierPathsWithoutConsumingFutureVisits() {
        var inspect: (() -> Void)?
        var examined: [Int] = []
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
        let paths = graph.search(
            fromAnyOf: [0],
            using: .bfs().observing(.vertexExamined) { vertex in
                examined.append(vertex)
                if vertex == 2 { inspect?() }
            }
        ).settledPaths()
        inspect = { [weak paths] in
            #expect(paths?.hasReached(1) == true)
            #expect(paths?.distance(to: 1) == 1)
            #expect(paths?.origin(of: 1) == 0)
            #expect(paths?.path(to: 1)?.vertices == [0, 1])
            #expect(paths?.predecessorEdge(of: 1)?.source == 0)
            #expect(paths?.hasReached(2) == false)
            #expect(paths?[2] == nil)
            #expect(paths?.path(to: 3) == nil)
        }

        #expect(paths[2] == 2)
        #expect(examined == [0, 1, 2])
        #expect(paths[3] == 3)
        #expect(paths[4] == nil)
        #expect(paths[1] == 1)
        #expect(examined == [0, 1, 2, 3])
    }

    @MainActor
    @Test func cancellationInAnObserverAllowsAFreshSearch() async throws {
        let graph = try InlineGraph(edges: [(0, 1), (1, 2), (2, 3)]).withTaskCancellation { $0 }
        var examined: [Int] = []
        var inspect: (() -> Void)?
        let paths = graph.search(
            from: 0,
            using: .bfs().observing(.vertexExamined) { vertex in
                examined.append(vertex)
                if vertex == 2 { inspect?() }
            }
        ).settledPaths()
        inspect = { [weak paths] in
            #expect(paths?[1] == 1)
            #expect(paths?[3] == nil)
            withUnsafeCurrentTask { $0?.cancel() }
        }

        await Task { @MainActor in
            #expect(paths[3] == nil)
            #expect(Task.isCancelled)
        }.value
        #expect(!paths.hasReached(1))
        inspect = nil
        #expect(paths.path(to: 3)?.vertices == [0, 1, 2, 3])
        #expect(examined == [0, 1, 2, 0, 1, 2, 3])
    }

    private struct Vertex: Hashable {
        let id: Int
        var onHash: (() -> Void)?
        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) {
            hasher.combine(id)
            onHash?()
        }
    }

    private struct Visit: SettledVisit {
        let currentVertex: Vertex
        var origin: Vertex { currentVertex }
        var settledPredecessor: Int? { nil }
        var settledDistance: Int { 0 }
    }

    @Test func hashingAKeyCannotReenterTheLabelTableDuringReadsOrWrites() {
        var inspect: (() -> Void)?
        let vertices = [Vertex(id: 0), Vertex(id: 1, onHash: { inspect?() })]
        let paths = AlgorithmResults<Visit, Never> { _ in
            AnyIterator(vertices.lazy.map { Visit(currentVertex: $0) }.makeIterator())
        }.settledPaths()

        #expect(paths[vertices[0]] == 0)
        let second = Vertex(id: 1)
        var nested: [Int?] = []
        let query = Vertex(id: 1, onHash: { [weak paths] in nested.append(paths?[second]) })
        var reached: [Bool] = []
        inspect = { [weak paths] in reached.append(paths?.hasReached(second) == true) }
        #expect(paths[query] == 0)
        #expect(!nested.isEmpty && nested.allSatisfy { $0 == nil })
        #expect(!reached.isEmpty && !reached.contains(true))
        #expect(paths.hasReached(second))
    }
}
