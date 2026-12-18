import Graphs
import Testing

struct SavedRouteEndpointTests {
    // Two branches merge at 3. Edges 3 and 4 are distinct parallel ties.
    private final class Network: IncidenceGraph, VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let origins = [0, 0, 1, 2, 2, 3]
        var targets: [Int?] = [1, 2, 3, 3, 3, 4]
        var destinationReads: [Int] = []
        var rows = 0

        func vertices() -> ClosedRange<Int> { 0 ... 4 }

        func outgoingEdges(of vertex: Int) -> [Int] {
            rows += 1
            return origins.indices.filter { origins[$0] == vertex && targets[$0] != nil }
        }

        func source(of edge: Int) -> Int? { targets[edge] == nil ? nil : origins[edge] }

        func destination(of edge: Int) -> Int? {
            destinationReads.append(edge)
            return targets[edge]
        }
    }

    @Test func aCustomRowCannotUseAnUnrelatedEdgeAsAnotherTie() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2)])
        let first = SimpleEdge(source: 0, destination: 1)
        let second = SimpleEdge(source: 0, destination: 2)
        let saved = ShortestPathsWithAllPredecessors<Int, SimpleEdge<Int>, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(1), 2: .finite(1)],
            predecessors: [1: [first, second], 2: [second]]
        )
        #expect(saved.path(to: 1, in: graph)?.edges == [first])
        #expect(saved.allPaths(to: 1, in: graph).map(\.edges) == [[first]])
        #expect(saved.paths(to: 1, in: graph).map(\.edges) == [[first]])
        #expect(saved.predecessorSubgraph(to: 1, in: graph) == nil)
    }

    @Test func aChangedIntermediateEdgeCannotProduceAnInconsistentPath() {
        let graph = Network()
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let rows = graph.rows
        #expect(saved.allPaths(to: 4, in: graph).map(\.edges) == [[0, 2, 5], [1, 3, 5], [1, 4, 5]])
        graph.targets[0] = 2
        #expect(saved.path(to: 4, in: graph) == nil)
        #expect(saved.allPaths(to: 4, in: graph).map(\.edges) == [[1, 3, 5], [1, 4, 5]])
        #expect(saved.paths(to: 4, in: graph).map(\.edges) == [[1, 3, 5], [1, 4, 5]])
        graph.targets[5] = nil
        #expect(saved.allPaths(to: 4, in: graph).isEmpty)
        #expect(saved.paths(to: 4, in: graph).makeIterator().next() == nil)
        #expect(graph.rows == rows)
    }

    @Test func lazyReadsCheckOnlyTheCurrentBranchAndSkipInvalidLaterTies() {
        let graph = Network()
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        graph.targets[3] = 4
        graph.destinationReads.removeAll()
        let routes = saved.paths(to: 4, in: graph)
        let iterator = routes.makeIterator()
        #expect(graph.destinationReads.isEmpty)
        #expect(iterator.next()?.edges == [0, 2, 5])
        #expect(graph.destinationReads == [5, 2, 0])
        #expect(iterator.next()?.edges == [1, 4, 5])
        #expect(iterator.next() == nil)
        #expect(saved.allPaths(to: 4, in: graph).map(\.edges) == [[0, 2, 5], [1, 4, 5]])
    }

    @Test func aPredecessorViewCannotIncludeARetargetedEdge() throws {
        let graph = Network()
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let view = try #require(saved.predecessorSubgraph(to: 4, in: graph))
        #expect(Array(view.outgoingEdges(of: 2)) == [3, 4])
        graph.targets[4] = 1
        #expect(saved.predecessorSubgraph(to: 4, in: graph) == nil)
        #expect(saved.predecessorSubgraph(to: 2, in: graph)?.vertexCount == 2)
        graph.targets[4] = nil
        #expect(saved.predecessorSubgraph(to: 4, in: graph) == nil)
    }

    @Test func completingParallelRoutesDoesNotRehashTheSourceForEveryTie() {
        final class Counter { var hashes = 0 }
        struct Stop: Hashable {
            let id: Int
            let counter: Counter
            static func == (lhs: Stop, rhs: Stop) -> Bool { lhs.id == rhs.id }
            func hash(into hasher: inout Hasher) {
                counter.hashes += 1
                hasher.combine(id)
            }
        }

        let source = Stop(id: 0, counter: Counter())
        let target = Stop(id: 1, counter: Counter())
        let graph = InlineGraph(edges: Array(repeating: (source, target), count: 128))
        let saved = graph.shortestPaths(from: source, using: .bfs().recordingAllPredecessors())
        source.counter.hashes = 0
        #expect(saved.allPaths(to: target, in: graph).count == 128)
        #expect(source.counter.hashes < 16)
    }
}
