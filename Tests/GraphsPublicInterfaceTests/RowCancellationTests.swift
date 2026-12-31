import Graphs
import Testing

struct RowCancellationTests {
    private final class Isolates: IncidenceGraph, VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = SimpleEdge<Int>

        let vertexCount = 4
        var cancelAt: Int?
        var listings = 0
        var sources: [Int] = []

        func vertices() -> AnyIterator<Int> {
            listings += 1
            var iterator = (0 ..< vertexCount).makeIterator()
            return AnyIterator {
                guard let vertex = iterator.next() else { return nil }
                self.sources.append(vertex)
                if vertex == self.cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
                return vertex
            }
        }

        func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] { [] }
        func source(of edge: EdgeDescriptor) -> Int? { edge.source }
        func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
    }

    private struct Rows: ShortestDistancesAlgorithm, SingleSourceShortestPathAlgorithm {
        typealias Graph = CancellableGraphView<Isolates>
        typealias Event = Never
        typealias Distance = Int
        typealias Weight = Int
        let start: (Int) -> Void

        func shortestDistances<Map: MutablePropertyMap<Int, Int?>>(
            from source: Int,
            in graph: Graph,
            storingIn row: inout Map,
            observation: AlgorithmObservation<Never>?
        ) -> Bool {
            start(source)
            row[source] = 0
            return true
        }

        func shortestPaths(
            from source: Int,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int> {
            start(source)
            return .init(source: source, distances: [source: .finite(0)], predecessors: [:], hasNegativeCycle: false)
        }
    }

    @Test(arguments: [false, true], [false, true])
    func cancellingBeforeOrDuringTheSourceReadSkipsTheStrategy(paths: Bool, before: Bool) async {
        await Task {
            let graph = Isolates()
            graph.cancelAt = 1
            var started: [Int] = []
            let strategy = Rows { started.append($0) }
            let answer: [Int]? = try? graph.withTaskCancellation { view in
                if before { withUnsafeCurrentTask { $0?.cancel() } }
                let rows: [Int] =
                    paths
                    ? view.lazy.shortestPathsForAllPairs(repeating: strategy).compactMap(\.source)
                    : view.lazy.shortestDistancesForAllPairs(repeating: strategy).map(\.source)
                #expect(rows == (before ? [] : [0]))
                return rows
            }
            #expect(answer == nil)
            #expect(graph.listings == (before ? 0 : 1))
            #expect(graph.sources == (before ? [] : [0, 1]))
            #expect(started == (before ? [] : [0]))
        }.value
    }

    @Test(arguments: [false, true], [false, true])
    func bufferedVerticesStopAtTheInterruptedSearch(paths: Bool, during: Bool) async {
        await Task {
            let tree = LazyTree(root: 0) { vertex in vertex < 3 ? [vertex + 1] : [] }
            let answer = try? tree.withTaskCancellation { view in
                let indexed = view.indexed()
                let examine: (Int) -> Void = { _ in
                    if during { withUnsafeCurrentTask { $0?.cancel() } }
                }
                func check<S: Sequence>(_ rows: S) {
                    var iterator = rows.makeIterator()
                    let first = iterator.next()
                    #expect((first == nil) == during)
                    if !during { withUnsafeCurrentTask { $0?.cancel() } }
                    #expect(iterator.next() == nil)
                    #expect(iterator.next() == nil)
                }
                if paths {
                    check(indexed.lazy.shortestPathsForAllPairs(repeating: .bfs().observing(.vertexExamined, examine)))
                } else {
                    check(indexed.lazy.shortestDistancesForAllPairs(repeating: .bfs().observing(.vertexExamined, examine)))
                }
                return true
            }
            #expect(answer == nil)
        }.value
    }

    @Test func openingIteratorsDoesNotConsumeSinglePassListings() {
        let graph = Isolates()
        var distances = graph.lazy.shortestDistancesForAllPairs(repeating: .bfs()).makeIterator()
        var paths = graph.lazy.shortestPathsForAllPairs(repeating: .bfs()).makeIterator()
        #expect(graph.listings == 0)
        #expect(distances.next()?.source == 0)
        #expect(graph.listings == 1)
        #expect(paths.next()?.source == 0)
        // Each iterator opens just one listing, including the saved row.
        #expect(graph.listings == 2)
    }

    @Test func anExpansionLimitAppliesToEachRowIndependently() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let strategy = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().stoppingAfterExpanding(1)
        #expect(graph.lazy.shortestDistancesForAllPairs(repeating: strategy).map(\.source) == [0, 1, 2])
        let paths = Array(graph.lazy.shortestPathsForAllPairs(repeating: strategy))
        #expect(paths.compactMap(\.source) == [0, 1, 2])
        #expect(paths.map(\.isComplete) == [false, false, true])
    }

    @Test func ordinaryRowsKeepTheirSourcesInACancelledTask() async {
        await Task {
            let graph = Isolates()
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(graph.lazy.shortestDistancesForAllPairs(repeating: .bfs()).map(\.source) == [0, 1, 2, 3])
            #expect(graph.lazy.shortestPathsForAllPairs(repeating: .bfs()).compactMap(\.source) == [0, 1, 2, 3])
        }.value
    }
}
