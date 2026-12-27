import Graphs
import Testing

struct SinglePassPredecessorTests {
    private final class Input: IncidenceGraph, VertexListGraph {
        let listing = [3, 5, 2, 4, 0, 1]
        let arcs = [(0, 2), (0, 1), (0, 2), (0, 4), (1, 3), (2, 3), (2, 1), (1, 2), (5, 3)]
        var opened: [Int] = []
        var listings = 0
        var inspected: Set<Int> = []
        var vertexCount: Int { listing.count }

        func vertices() -> [Int] {
            listings += 1
            return listings == 1 ? listing : []
        }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            defer { opened.append(vertex) }
            let edges = opened.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
            return AnyIterator(edges.makeIterator())
        }
        func outDegree(of vertex: Int) -> Int { arcs.count { $0.0 == vertex } }
        func source(of edge: Int) -> Int? {
            inspected.insert(edge)
            return arcs[edge].0
        }
        func destination(of edge: Int) -> Int? {
            inspected.insert(edge)
            return arcs[edge].1
        }
    }

    private func check<W>(_ saved: ShortestPathsWithAllPredecessors<Int, Int, W>, in graph: Input, cycles: Bool) throws {
        #expect(saved.shortestPath(where: { $0 == 3 }, in: graph)?.edges == saved.path(to: 3, in: graph)?.edges)
        let view = try #require(saved.predecessorSubgraph(to: 3, in: graph))
        #expect(Array(view.vertices()) == [3, 2, 0, 1])
        #expect(Array(view.outgoingEdges(of: 0)) == [0, 1, 2])
        #expect(Array(view.outgoingEdges(of: 2)) == (cycles ? [5, 6] : [5]))
        #expect(view.edge(from: 0, to: 2) == 0)
        #expect(view.reachableVertices(from: 0) == [0, 1, 2, 3])
        let other = try #require(saved.predecessorSubgraph(to: 4, in: graph))
        #expect(Array(other.vertices()) == [4, 0])
        #expect(Array(other.outgoingEdges(of: 0)) == [3])
        #expect(graph.listings == 1)
        #expect(graph.opened.sorted() == [0, 1, 2, 3, 4])
    }

    @Test func selectingTheNearestGoalKeepsEveryRouteToIt() throws {
        let graph = Input()
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let goals: Set = [2, 3, 5]
        let nearest = try #require(saved.closestVertex(where: goals.contains))
        #expect(nearest == 2)
        #expect(saved.shortestDistance(where: goals.contains) == 1)
        #expect(saved.allPaths(to: nearest, in: graph).map(\.edges) == [[0], [2]])
        #expect(saved.shortestDistance { $0 == 0 } == 0)
        #expect(saved.closestVertex { $0 == 5 } == nil)
        #expect(graph.listings == 1)
        #expect(graph.opened.sorted() == [0, 1, 2, 3, 4])
    }

    @Test func nearestRouteReadsOnlyTheWinningChain() {
        let graph = Input()
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        graph.inspected = []
        #expect(saved.shortestPath(where: { $0 == 5 }, in: graph) == nil)
        #expect(saved.shortestPath(where: { $0 == 0 }, in: graph)?.vertices == [0])
        #expect(graph.inspected.isEmpty)
        let goals: Set = [2, 3, 5]
        #expect(saved.shortestPath(where: goals.contains, in: graph)?.edges == [0])
        #expect(graph.inspected == [0])
        #expect(graph.listings == 1)
        #expect(graph.opened.sorted() == [0, 1, 2, 3, 4])
    }

    @Test(arguments: [1, 5])
    func cancellingGoalSelectionSkipsReconstruction(after limit: Int) async {
        await Task {
            let graph = Input()
            let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
            graph.inspected = []
            var calls = 0
            let completed = try? graph.withTaskCancellation { view in
                let route = saved.shortestPath(
                    where: { vertex in
                        calls += 1
                        if calls == limit { withUnsafeCurrentTask { $0?.cancel() } }
                        return vertex != 0
                    },
                    in: view
                )
                #expect(route == nil)
                return true
            }
            #expect(completed == nil)
            #expect(calls == limit)
            #expect(graph.inspected.isEmpty)
            #expect(saved.shortestPath(where: { $0 == 2 }, in: graph)?.edges == [0])
        }.value
    }

    @Test(arguments: [false, true])
    func nearestGoalScansOnlySavedFiniteLabels(complete: Bool) {
        let saved = ShortestPathsWithAllPredecessors<Int, Int, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(1), 2: .finite(1), 3: .infinite],
            predecessors: [1: [1], 2: [0]],
            isComplete: complete
        )
        var calls: [Int] = []
        func match(_ vertex: Int) -> Bool {
            calls.append(vertex)
            return vertex != 0
        }
        let nearest = saved.closestVertex(where: match)
        #expect(complete ? (nearest == 1 || nearest == 2) : nearest == nil)
        #expect(calls.sorted() == (complete ? [0, 1, 2] : []))
        calls = []
        #expect(saved.shortestDistance(where: match) == (complete ? 1 : nil))
        #expect(calls.sorted() == (complete ? [0, 1, 2] : []))
        calls = []
        let route = saved.shortestPath(where: match, in: Input())
        #expect(complete ? (route?.vertices == [0, 1] || route?.vertices == [0, 2]) : route == nil)
        #expect(calls.sorted() == (complete ? [0, 1, 2] : []))
    }

    @Test func breadthFirstViewsKeepParallelEdgesAndListingOrder() throws {
        let graph = Input()
        try check(graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors()), in: graph, cycles: false)
    }

    @Test func sortedPredecessorsKeepBothOrdersAcrossDestinations() throws {
        let input = Input()
        var comparisons = 0
        let graph = input.induced(by: [2, 0, 3, 1, 5, 4]).orderingOutgoingEdges {
            comparisons += 1
            return $0 > $1
        }
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let work = comparisons
        let paths = try #require(saved.predecessorSubgraph(to: 3, in: graph))
        #expect(Array(paths.outgoingEdges(of: 0)) == [2, 1, 0])
        #expect(paths.edge(from: 0, to: 2) == 2)
        #expect(Array(paths.edges()) == [5, 0, 1, 2, 4])
        #expect(paths.edgeCount == 5)
        let other = try #require(saved.predecessorSubgraph(to: 2, in: graph))
        #expect(Array(other.edges()) == [0, 2])
        #expect(Array(other.outgoingEdges(of: 0)) == [2, 0])
        #expect(comparisons == work)
        #expect(input.listings == 1)
        #expect(input.opened.sorted() == [0, 1, 2, 3, 4])
    }

    @Test func aDiscoveryLimitStopsFilteringAfterTheFirstVisibleSortedEdge() {
        let input = Input()
        var inspected: [Int] = []
        let graph = input.induced(by: 0 ... 5).orderingOutgoingEdges(by: >).filterEdges { edge in
            inspected.append(edge)
            return edge != 3
        }
        let saved = graph.shortestPaths(from: 0, using: .bfs().stoppingAfterDiscovering(2).recordingAllPredecessors())
        #expect(!saved.isComplete)
        #expect(inspected.prefix(2) == [3, 2])
        #expect(inspected.allSatisfy { $0 == 3 || $0 == 2 })
        #expect(input.opened == [0])
    }

    @Test func aFilterAfterSortingKeepsTheOriginalPredecessorListing() throws {
        let input = Input()
        let graph = input.induced(by: 0 ... 5).orderingOutgoingEdges(by: >).filterEdges { $0 != 3 }
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let view = try #require(saved.predecessorSubgraph(to: 2, in: graph))
        #expect(Array(view.outgoingEdges(of: 0)) == [2, 0])
        #expect(Array(view.edges()) == [0, 2])
        #expect(Array(view.memoized().edges()) == [0, 2])
        #expect(input.opened.sorted() == [0, 1, 2, 3])
    }

    @Test func anUnsortedSelectionListsSavedEdgesWithoutReopeningTheSource() throws {
        let input = Input()
        let graph = input.induced(by: [2, 0, 3, 1, 5, 4])
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let view = try #require(saved.predecessorSubgraph(to: 3, in: graph))
        #expect(view.edges().first(where: { _ in true }) == 5)
        #expect(Array(view.edges()) == [5, 0, 1, 2, 4])
        #expect(view.edgeCount == 5)
        #expect(input.opened.sorted() == [0, 1, 2, 3, 4])
    }

    @Test func sortingAndFilteringASavedSelectionKeepsTheOriginalListing() throws {
        let input = Input()
        let graph = input.induced(by: [2, 0, 3, 1, 5, 4]).orderingOutgoingEdges(by: >)
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let view = try #require(saved.predecessorSubgraph(to: 3, in: graph))
        let sorted = view.orderingOutgoingEdges(by: <).filterEdges { $0 != 1 }
        let next = sorted.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let paths = try #require(next.predecessorSubgraph(to: 3, in: sorted))
        #expect(Array(paths.outgoingEdges(of: 0)) == [0, 2])
        #expect(Array(paths.edges()) == [5, 0, 2])
        let again = view.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let original = try #require(again.predecessorSubgraph(to: 2, in: view))
        #expect(Array(original.outgoingEdges(of: 0)) == [2, 0])
        #expect(Array(original.edges()) == [0, 2])
        #expect(input.opened.sorted() == [0, 1, 2, 3, 4])
    }

    @Test func sortedPredecessorsListParallelRoadsInOriginalOrder() throws {
        struct Roads: UndirectedIncidenceGraph, VertexListGraph {
            func vertices() -> [Int] { [0, 1] }
            var vertexCount: Int { 2 }
            func outgoingEdges(of vertex: Int) -> [Int] { [vertex, vertex + 2] }
            func outDegree(of vertex: Int) -> Int { 2 }
            func source(of edge: Int) -> Int? { edge % 2 }
            func destination(of edge: Int) -> Int? { 1 - edge % 2 }
            func edgeIdentity(of edge: Int) -> Int { edge / 2 }
        }
        let graph = Roads().induced(by: [1, 0]).orderingOutgoingEdges(by: >)
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let paths = try #require(saved.predecessorSubgraph(to: 1, in: graph))
        #expect(Array(paths.outgoingEdges(of: 0)) == [2, 0])
        #expect(Array(paths.edges()) == [0, 2])
        #expect(!paths.exposesBothIncidences)
    }

    @Test func sortedPredecessorsDoNotDoublePairedEdges() throws {
        var base = KeyedGraph<Int, Int, Int>(vertices: 0 ... 2, key: { $0 })
        base.addEdge(from: 0, to: 1, value: 0)
        base.addEdge(from: 0, to: 2, value: 1)
        base.addEdge(from: 0, to: 1, value: 2)
        let graph = base.undirected().induced(by: [0, 1, 2]).orderingOutgoingEdges { base[$0.base] > base[$1.base] }
        for (start, end) in [(0, 1), (1, 0)] {
            let saved = graph.shortestPaths(from: start, using: .bfs().recordingAllPredecessors())
            let paths = try #require(saved.predecessorSubgraph(to: end, in: graph))
            #expect(paths.outgoingEdges(of: start).map { base[$0.base] } == [2, 0])
            #expect(paths.edges().map { base[$0.base] } == [0, 2])
            #expect(paths.edgeCount == 2)
        }
    }

    @Test func hopBoundaryDoesNotReopenExaminedRows() throws {
        let graph = Input()
        let saved = graph.shortestPaths(from: 0, using: .bfs().withinHops(1).recordingAllPredecessors())
        let view = try #require(saved.predecessorSubgraph(to: 2, in: graph))
        #expect(Array(view.vertices()) == [2, 0])
        #expect(Array(view.outgoingEdges(of: 0)) == [0, 2])
        #expect(Array(view.outgoingEdges(of: 2)).isEmpty)
        #expect(graph.opened.sorted() == [0, 1, 2, 4])
        #expect(graph.listings == 1)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test(arguments: [false, true])
        func bucketViewsKeepZeroCostCycles(deque: Bool) throws {
            let graph = Input()
            let cost = CostDefinition<Input, Int> { edge, _ in edge >= 6 ? 0 : 1 }
            if deque {
                try check(graph.shortestPaths(from: 0, using: .zeroOneBFS(weight: cost).recordingAllPredecessors()), in: graph, cycles: true)
            } else {
                try check(graph.shortestPaths(from: 0, using: .dial(maximumEdgeWeight: 1, weight: cost).recordingAllPredecessors()), in: graph, cycles: true)
            }
        }

        @Test(arguments: [false, true])
        func priorityQueueViewsKeepZeroCostCycles(uniform: Bool) throws {
            let graph = Input()
            let cost = CostDefinition<Input, UInt> { edge, _ in edge >= 6 ? 0 : 1 }
            if uniform {
                try check(graph.shortestPaths(from: 0, using: .uniformCostSearch(weight: cost).recordingAllPredecessors()), in: graph, cycles: true)
            } else {
                try check(graph.shortestPaths(from: 0, using: .dijkstra(weight: cost).recordingAllPredecessors()), in: graph, cycles: true)
            }
        }
    #endif
}
