import Graphs
import Testing

struct SearchRowReplayTests {
    private final class Input: IncidenceGraph, VertexListGraph {
        let edges = [(0, 1), (1, 2), (1, 2), (1, 3), (2, 0)]
        var opened: [Int] = []
        var pulled: [Int] = []
        var listings = 0
        var sources: [Int] = []
        var destinations = 0
        let vertexCount = 5

        func vertices() -> AnyIterator<Int> {
            listings += 1
            var iterator = (listings == 1 ? [0, 1, 2, 3, 4] : []).makeIterator()
            return AnyIterator {
                guard let vertex = iterator.next() else { return nil }
                self.sources.append(vertex)
                return vertex
            }
        }

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            let repeated = opened.contains(vertex)
            opened.append(vertex)
            var iterator = edges.indices.filter { !repeated && edges[$0].0 == vertex }.makeIterator()
            return AnyIterator {
                guard let edge = iterator.next() else { return nil }
                self.pulled.append(edge)
                return edge
            }
        }

        func source(of edge: Int) -> Int? { edges[edge].0 }
        func destination(of edge: Int) -> Int? {
            destinations += 1
            return edges[edge].1
        }
        func outDegree(of vertex: Int) -> Int { edges.filter { $0.0 == vertex }.count }
    }

    private func check<A>(_ strategy: A)
    where A: SingleSourceShortestPathAlgorithm & ShortestDistancesAlgorithm, A.Graph == Input, A.Distance == Int, A.Weight == Int {
        let sparse = Input()
        var iterator = sparse.distanceRows(using: strategy).makeIterator()
        #expect(sparse.listings == 0)
        #expect(iterator.next()?.distances == [0: 0, 1: 1, 2: 2, 3: 2])
        #expect(sparse.sources == [0])
        #expect(iterator.next()?.distances == [1: 0, 2: 1, 3: 1, 0: 2])
        #expect(sparse.sources == [0, 1])
        #expect(sparse.opened.sorted() == [0, 1, 2, 3])

        let saved = Input()
        let paths = Array(saved.shortestPathRows(using: strategy))
        #expect(paths.compactMap(\.source) == [0, 1, 2, 3, 4])
        #expect(paths.first?.distance(to: 4) == .infinite)
        #expect(paths.last?.distance(to: 1) == .infinite)
        #expect(paths.dropFirst().first?.path(to: 0, in: saved)?.edges == [1, 4])

        let all = Input()
        let table = all.shortestPathsForAllPairs(using: strategy.allPairs())
        #expect(table.distance(from: 1, to: 0) == .finite(2))
        #expect(table.distance(from: 4, to: 1) == .infinite)
        for graph in [saved, all] {
            #expect(graph.listings == 1)
            #expect(graph.opened.sorted() == [0, 1, 2, 3, 4])
            #expect(graph.pulled.sorted() == Array(graph.edges.indices))
        }
    }

    @Test func breadthFirstRows() {
        check(BFSSearch<Input>())
        check(BFSSearch<Input>().allowingTraversal { $0.to != 4 })
    }

    @Test func allPairsStopsPullingSourcesAfterAnIncompleteRow() {
        let graph = Input()
        let strategy = BFSSearch<Input>().stoppingAfterExpanding(1)
        let table = graph.shortestPathsForAllPairs(using: strategy.allPairs())
        #expect(table.distances.isEmpty && table.predecessors.isEmpty)
        #expect(graph.sources == [0])
        #expect(graph.opened == [0])
    }

    @Test func filtersKeepTheReplayRequirementsOfTheirBase() {
        let input = Input()
        let filtered = input.filterEdges { $0 != 1 }
        let paths = Array(filtered.shortestPathRows(using: .bfs()))
        #expect(paths.first?.path(to: 2, in: filtered)?.edges == [0, 2])
        #expect(paths.dropFirst().first?.path(to: 2, in: filtered)?.edges == [2])
        #expect(input.opened.sorted() == [0, 1, 2, 3, 4])
        #expect(input.pulled.sorted() == Array(input.edges.indices))
    }

    @Test func limitedSearchResumesAnUnfinishedRowFromTheStart() {
        let graph = Input()
        let strategy = BFSSearch<Input>().stoppingAfterDiscovering(3)
        var rows = graph.shortestPathRows(using: strategy).makeIterator()
        #expect(rows.next()?.isComplete == false)
        #expect(graph.pulled == [0, 1])
        #expect(rows.next()?.distance(to: 3) == .finite(1))
        #expect(graph.pulled == [0, 1, 2, 3])
        #expect(graph.opened == [0, 1])
    }

    @Test(arguments: [false, true])
    func cancellingAReplayedEdgeSkipsTheDestination(saved: Bool) async {
        await Task {
            let graph = Input()
            var examined: [Int] = []
            var lateEvents = 0
            let completed: Void? = try? graph.withTaskCancellation { view in
                let strategy = BFSSearch<CancellableGraphView<Input>>().observing { event in
                    if Task.isCancelled { lateEvents += 1 }
                    if case .edgeExamined(let edge) = event {
                        examined.append(edge)
                        if examined.count == 6 { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                }
                if saved {
                    #expect(view.shortestPathRows(using: strategy).compactMap(\.source) == [0])
                } else {
                    #expect(view.distanceRows(using: strategy).map(\.source) == [0])
                }
            }
            #expect(completed == nil)
            #expect(examined == [0, 1, 2, 3, 4, 1])
            #expect(lateEvents == 0)
            #expect(graph.destinations == 5)
            #expect(graph.pulled == [0, 1, 2, 3, 4])
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func dijkstraRows() {
            check(DijkstraSearch<Input, Nonnegative<Int>>(weight: .uniform(Nonnegative(1))))
        }

        @Test func replayUsesTheCurrentCostAndSendsEveryEvent() {
            let graph = Input()
            var weights = [1, 9, 3, 2, 1]
            var events: [Int] = []
            let strategy = DijkstraSearch<Input, Nonnegative<Int>>(weight: .edge { Nonnegative(weights[$0]) })
                .observing(.edgeExamined) { events.append($0) }
            var rows = graph.shortestPathRows(using: strategy).makeIterator()
            #expect(rows.next()?.path(to: 2, in: graph)?.edges == [0, 2])
            weights[1] = 1
            #expect(rows.next()?.path(to: 2, in: graph)?.edges == [1])
            #expect(events == [0, 1, 2, 3, 4, 1, 2, 3, 4, 0])
            #expect(graph.pulled == [0, 1, 2, 3, 4])
        }
    #endif
}
