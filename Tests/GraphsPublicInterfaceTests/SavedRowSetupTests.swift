import Graphs
import Testing

struct SavedRowSetupTests {
    private final class Vertex: Hashable {
        var onHash: (() -> Void)?

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

        func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
            onHash?()
        }
    }

    enum Method: CaseIterable, Sendable {
        case bfs
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            case dijkstra, uniformCost, dial, zeroOne
        #endif
    }

    @Test(arguments: Method.allCases, [1, 3])
    func cancellingBufferedDistancesStopsBeforeSearch(_ method: Method, stop: Int) async throws {
        try await Task {
            let vertices = [Vertex(), Vertex(), Vertex(), Vertex()]
            let graph = LazyIncidenceGraph { (_: Vertex) -> [Vertex] in [] }.withVertices(vertices)
            let view = try graph.withTaskCancellation { $0 }
            var laterKeys = 0
            var events = 0
            vertices[stop].onHash = { withUnsafeCurrentTask { $0?.cancel() } }
            for vertex in vertices where vertex !== vertices[stop] {
                vertex.onHash = { if Task.isCancelled { laterKeys += 1 } }
            }

            func check<S: Sequence>(_ rows: S) {
                var iterator = rows.makeIterator()
                #expect(iterator.next() == nil)
                #expect(iterator.next() == nil)
            }
            switch method {
                case .bfs:
                    check(view.lazy.shortestPathsForAllPairs(repeating: .bfs().observing { _ in events += 1 }))
                #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                    case .dijkstra:
                        check(view.lazy.shortestPathsForAllPairs(repeating: .dijkstra(weight: .unit).observing { _ in events += 1 }))
                    case .uniformCost:
                        check(view.lazy.shortestPathsForAllPairs(repeating: .uniformCostSearch(weight: .unit).observing { _ in events += 1 }))
                    case .dial:
                        check(view.lazy.shortestPathsForAllPairs(repeating: .dial(maximumEdgeWeight: 1, weight: .uniform(1)).observing { _ in events += 1 }))
                    case .zeroOne:
                        check(view.lazy.shortestPathsForAllPairs(repeating: .zeroOneBFS(weight: .uniform(1)).observing { _ in events += 1 }))
                #endif
            }
            #expect(Task.isCancelled)
            #expect(laterKeys == 0)
            #expect(events == 0)
            for vertex in vertices { vertex.onHash = nil }
            let row = graph.shortestPaths(from: vertices[0], using: .bfs())
            #expect(row.isComplete && row.distances.count == vertices.count)
        }.value
    }

    @Test func alreadyCancelledSearchDoesNotDiscoverItsRoot() async throws {
        try await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            let view = try graph.withTaskCancellation { $0 }
            var events = 0
            withUnsafeCurrentTask { $0?.cancel() }
            let row = view.shortestPaths(from: 0, using: .bfs().observing { _ in events += 1 })
            #expect(!row.isComplete && row.distances.isEmpty && row.predecessors.isEmpty)
            #expect(events == 0)
            #expect(graph.shortestPaths(from: 0, using: .bfs()).distance(to: 1) == .finite(1))
        }.value
    }

    @Test func recordingDepthsFollowsTheSearchGraphsCancellationPolicy() async throws {
        try await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            let view = try graph.withTaskCancellation { $0 }
            let checked = view.search(from: 0, using: .bfs())
            let saved = Array(checked)
            withUnsafeCurrentTask { $0?.cancel() }

            var hops: [Int: Int] = [:]
            checked.recordDepths(in: &hops.propertyMap)
            #expect(hops.isEmpty)
            saved.recordDepths(in: &hops.propertyMap)
            #expect(hops == [0: 0, 1: 1])
            hops.removeAll()
            graph.search(from: 0, using: .bfs()).recordDepths(in: &hops.propertyMap)
            #expect(hops == [0: 0, 1: 1])
        }.value
    }

    enum Projection: CaseIterable {
        case bfs, bfsMap, recordedDepths
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            case uniformRow, uniformMap
        #endif
    }

    @Test(arguments: Projection.allCases, [false, true])
    func savedVisitRead(_ projection: Projection, interrupt: Bool) async throws {
        try await Task {
            let root = Vertex()
            let middle = Vertex()
            let end = Vertex()
            let graph = InlineGraph<Vertex, SimpleEdge<Vertex>>(edges: [(root, middle), (middle, end)])
            let view = try graph.withTaskCancellation { $0 }
            var laterReads = 0
            func finished(_ vertex: Vertex) {
                guard vertex === end, interrupt else { return }
                // Cancel on the first label read after expansion, before storing the visit.
                end.onHash = {
                    if Task.isCancelled { laterReads += 1 }
                    withUnsafeCurrentTask { $0?.cancel() }
                }
            }
            func check<W>(_ paths: BoundPaths<CancellableGraphView<InlineGraph<Vertex, SimpleEdge<Vertex>>>, W>) where W: FixedWidthInteger {
                let row = paths.unbound
                end.onHash = nil
                #expect(row.isComplete == !interrupt)
                #expect(row.distance(to: middle) == .finite(1))
                #expect(row.predecessors[middle]??.source === root)
                #expect(row.distance(to: end) == (interrupt ? .infinite : .finite(2)))
                #expect(row.predecessors[end]??.source === (interrupt ? nil : middle))
            }
            switch projection {
                case .bfs:
                    check(view.shortestPaths(from: root, using: .bfs().observing { if case .vertexFinished(let vertex) = $0 { finished(vertex) } }))
                case .bfsMap, .recordedDepths:
                    var map: [Vertex: Int] = [:]
                    typealias Line = InlineGraph<Vertex, SimpleEdge<Vertex>>
                    let strategy = BreadthFirstSearch<CancellableGraphView<Line>>().observing {
                        if case .vertexFinished(let vertex) = $0 { finished(vertex) }
                    }
                    if projection == .bfsMap {
                        let complete = view.shortestDistances(from: root, storingIn: &map.propertyMap, using: strategy)
                        #expect(complete == !interrupt)
                    } else {
                        view.search(from: root, using: strategy).recordDepths(in: &map.propertyMap)
                    }
                    end.onHash = nil
                    #expect(map[root] == 0)
                    #expect(map[middle] == 1)
                    #expect(map[end] == (interrupt ? nil : 2))
                #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                    case .uniformRow:
                        check(
                            view.shortestPaths(
                                from: root,
                                using: .uniformCostSearch(weight: .unit).observing { if case .vertexFinished(let vertex) = $0 { finished(vertex) } }
                            )
                        )
                    case .uniformMap:
                        var map = DictionaryPropertyMap<Vertex, UInt?>(defaultValue: nil)
                        let complete = view.shortestDistances(
                            from: root,
                            storingIn: &map,
                            using: .uniformCostSearch(weight: .unit).observing { if case .vertexFinished(let vertex) = $0 { finished(vertex) } }
                        )
                        end.onHash = nil
                        #expect(complete == !interrupt)
                        #expect(map[middle] == 1)
                        #expect(map[end] == (interrupt ? nil : 2))
                #endif
            }
            #expect(Task.isCancelled == interrupt)
            #expect(laterReads == 0)
        }.value
    }
}
