import Graphs
import Testing

struct RootCancellationTests {
    enum Query: CaseIterable, Sendable {
        case snapshot, reachability, traversal, distances, search

        func read<G: IncidenceGraph>(_ graph: G, roots: some Sequence<Int>) -> Set<Int>
        where G.VertexDescriptor == Int, G.EdgeDescriptor: Hashable {
            switch self {
                case .snapshot: Set(graph.snapshot(reachableFrom: roots).vertices())
                case .reachability: graph.reachableVertices(fromAnyOf: roots)
                case .traversal: graph.reachableVertices(fromAnyOf: roots, using: .bfs())
                case .distances: Set(graph.unweightedDistances(fromAnyOf: roots).keys)
                case .search: Set(graph.shortestDistances(fromAnyOf: roots, using: .bfs()).keys)
            }
        }
    }

    @Test(arguments: Query.allCases, [0, 2])
    func stopsReadingRoots(_ query: Query, after limit: Int) async {
        await Task {
            var reads = 0
            let roots = (0 ..< 20).lazy.map { vertex in
                reads += 1
                if reads == limit { withUnsafeCurrentTask { $0?.cancel() } }
                return vertex
            }
            let graph = InlineGraph(vertices: 0 ..< 20) { _ -> [Int] in [] }
            let answer = try? graph.withTaskCancellation { view in
                if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                return query.read(view.filterVertices { _ in true }.memoized(), roots: roots)
            }
            #expect(answer == nil)
            #expect(reads == limit)
            #expect(query.read(graph, roots: [3, 5, 3]) == [3, 5])
        }.value
    }

    @Test(arguments: Query.allCases)
    func stopsOpeningRowsAfterCancellation(_ query: Query) async {
        await Task {
            var rows: [Int] = []
            let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
                rows.append(vertex)
                withUnsafeCurrentTask { $0?.cancel() }
                return []
            }
            let result = try? graph.withTaskCancellation { view in
                query.read(view, roots: 0 ..< 20)
            }
            #expect(result == nil)
            #expect(rows.count == 1)
        }.value
    }
}

extension RootCancellationTests {
    private struct CancellingMap: MutablePropertyMap {
        var entries: [Int: Int] = [:]
        subscript(vertex: Int) -> Int? {
            get { entries[vertex] }
            set {
                entries[vertex] = newValue
                withUnsafeCurrentTask { $0?.cancel() }
            }
        }
    }

    @Test func cancellationInDistanceMapStopsBeforeTheNextRoot() async {
        await Task {
            var distances = CancellingMap()
            var reads: [Int] = []
            let roots = (0 ..< 20).lazy.map { vertex in
                reads.append(vertex)
                return vertex
            }
            let graph = InlineGraph(vertices: 0 ..< 20) { _ -> [Int] in [] }
            let result: Void? = try? graph.withTaskCancellation { view in
                view.unweightedDistances(fromAnyOf: roots, storingIn: &distances)
            }
            #expect(result == nil)
            #expect(distances.entries == [0: 0])
            #expect(reads == [0])
        }.value
    }

    @Test func interruptedSnapshotDoesNotExposeACompletedPrefix() async {
        await Task {
            let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
                if vertex == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return vertex == 2 ? [] : [vertex + 1]
            }
            let result = try? graph.withVertices(0 ... 2).withTaskCancellation { view in
                let snapshot = view.snapshot()
                #expect(snapshot.vertexCount == 0)
                #expect(snapshot.edgeCount == 0)
                #expect(snapshot.outgoingEdges(of: 0).isEmpty)
                #expect(snapshot.destination(of: .init(source: 0, destination: 1)) == nil)
                return snapshot.vertexCount
            }
            #expect(result == nil)
        }.value
    }
}

extension RootCancellationTests {
    @Test func completedQueriesReadSinglePassRootsOnce() throws {
        let graph = InlineGraph(edges: [(3, 1), (0, 1), (1, 2)])
        try graph.withTaskCancellation { view in
            var reads: [Int] = []
            let roots = [3, 3, 0].lazy.map { vertex in
                reads.append(vertex)
                return vertex
            }
            let search = view.search(fromAnyOf: AnyIterator(roots.makeIterator()), using: .bfs())
            #expect(search.map(\.currentVertex) == [3, 0, 1, 2])
            #expect(search.map(\.origin) == [3, 0, 3, 3])
            #expect(reads == [3, 3, 0])

            let snapshot = view.snapshot(reachableFrom: AnyIterator(roots.makeIterator()))
            #expect(Array(snapshot.vertices()) == [3, 0, 1, 2])
            #expect(snapshot.edgeCount == 3)
            #expect(reads == [3, 3, 0, 3, 3, 0])
        }
    }
}

extension RootCancellationTests {
    private typealias Network = CancellableGraphView<InlineGraph<Int, SimpleEdge<Int>>>

    private struct Strategy: MultiSourceSearchAlgorithm {
        typealias Graph = Network
        typealias SearchSequence = BreadthFirstSearchVisits<Network>
        typealias Event = SearchSequence.Event
        typealias Distance = Int
        let onSetup: ([Int]) -> Void
        let base = BreadthFirstSearch<Network>()

        func search(from source: Int, in graph: Network, observation: AlgorithmObservation<Event>?) -> SearchSequence {
            base.search(from: source, in: graph, observation: observation)
        }

        func search(fromAnyOf sources: [Int], in graph: Network, observation: AlgorithmObservation<Event>?) -> MultiSourceVisits<SearchSequence, Int> {
            onSetup(sources)
            return base.search(fromAnyOf: sources, in: graph, observation: observation)
        }

        func shortestDistances<Map: MutablePropertyMap<Int, Int?>>(
            from source: Int,
            in graph: Network,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            base.shortestDistances(from: source, in: graph, storingIn: &distances, observation: observation)
        }
    }

    enum Stop: CaseIterable, Sendable {
        case before, first, second, end, setup
    }

    @MainActor
    @Test(arguments: Stop.allCases)
    func interruptedSetupCannotReplayAPartialSetOfRoots(_ stop: Stop) async throws {
        let graph = try InlineGraph(edges: [(0, 1), (1, 3), (2, 3)]).withTaskCancellation { $0 }
        var saved: MultiSourceVisits<BreadthFirstSearchVisits<Network>, Int>?
        var pulls: [Stop] = []
        var setups: [[Int]] = []
        await Task { @MainActor in
            var iterator = [Stop.first, .second, .end].makeIterator()
            let roots = AnyIterator<Int> {
                guard let step = iterator.next() else { return nil }
                pulls.append(step)
                if step == stop { withUnsafeCurrentTask { $0?.cancel() } }
                return step == .end ? nil : (step == .first ? 0 : 2)
            }
            if stop == .before { withUnsafeCurrentTask { $0?.cancel() } }
            saved = graph.search(
                fromAnyOf: roots,
                using: Strategy { sources in
                    setups.append(sources)
                    if stop == .setup { withUnsafeCurrentTask { $0?.cancel() } }
                }
            )
            #expect(Task.isCancelled)
        }.value
        let visits = try #require(saved)
        #expect(setups == (stop == .setup ? [[0, 2]] : []))
        switch stop {
            case .before: #expect(pulls.isEmpty)
            case .first: #expect(pulls == [.first])
            case .second: #expect(pulls == [.first, .second])
            case .end, .setup: #expect(pulls == [.first, .second, .end])
        }
        #expect(visits.map(\.currentVertex).isEmpty)
        #expect(visits.settledPaths().path(to: 3) == nil)
    }

    @MainActor
    @Test func interruptedIterationCanRetryWithAllSavedRoots() async throws {
        let graph = try InlineGraph(edges: [(0, 1), (1, 3), (2, 3)]).withTaskCancellation { $0 }
        var examined: [Int] = []
        let roots = AnyIterator([0, 2].makeIterator())
        let paths = graph.search(
            fromAnyOf: roots,
            using: .bfs().observing(.vertexExamined) { vertex in
                examined.append(vertex)
                if examined.count == 2 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        ).settledPaths()
        await Task { @MainActor in
            #expect(paths.distance(to: 3) == nil)
            #expect(!paths.hasReached(0))
        }.value
        #expect(paths.path(to: 3)?.vertices == [2, 3])
        #expect(paths.origin(of: 3) == 2)
        #expect(paths.distance(to: 3) == 1)
        #expect(examined == [0, 2, 0, 2, 1, 3])
    }
}
