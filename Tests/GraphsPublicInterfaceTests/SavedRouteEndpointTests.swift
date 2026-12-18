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
        var onEndpoint: () -> Void = {}

        func vertices() -> ClosedRange<Int> { 0 ... 4 }

        func outgoingEdges(of vertex: Int) -> [Int] {
            rows += 1
            return origins.indices.filter { origins[$0] == vertex && targets[$0] != nil }
        }

        func source(of edge: Int) -> Int? {
            onEndpoint()
            return targets[edge] == nil ? nil : origins[edge]
        }

        func destination(of edge: Int) -> Int? {
            onEndpoint()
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

    enum Projection: CaseIterable, Sendable { case single, first, eager, lazy, subgraph }

    @Test(arguments: Projection.allCases, [0, 1, 2, 5, 6])
    func cancellingAnEndpointStopsReconstruction(_ projection: Projection, after limit: Int) async {
        await Task {
            let graph = Network()
            let single = graph.shortestPaths(from: 0, using: .bfs())
            let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
            let rows = graph.rows
            var reads = 0
            graph.onEndpoint = {
                reads += 1
                if reads == limit { withUnsafeCurrentTask { $0?.cancel() } }
            }
            let result: Void? = try? graph.withTaskCancellation { view in
                if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                switch projection {
                    case .single: #expect(single.path(to: 4, in: view) == nil)
                    case .first: #expect(saved.path(to: 4, in: view) == nil)
                    case .eager: #expect(saved.allPaths(to: 4, in: view).isEmpty)
                    case .lazy: #expect(saved.paths(to: 4, in: view).makeIterator().next() == nil)
                    case .subgraph: #expect(saved.predecessorSubgraph(to: 4, in: view) == nil)
                }
            }
            #expect(result == nil)
            #expect(reads == limit)
            #expect(single.path(to: 4, in: graph)?.edges == [0, 2, 5])
            #expect(saved.allPaths(to: 4, in: graph).count == 3)
            #expect(graph.rows == rows)
        }.value
    }

    @Test(arguments: [false, true])
    func interruptionDuringTheSecondTiePreservesOnlyPreviouslyYieldedPaths(lazy: Bool) async {
        await Task {
            let graph = Network()
            let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
            var reads = 0
            graph.onEndpoint = {
                reads += 1
                if reads == 7 { withUnsafeCurrentTask { $0?.cancel() } }
            }
            let result: Void? = try? graph.withTaskCancellation { view in
                if lazy {
                    let iterator = saved.paths(to: 4, in: view).makeIterator()
                    #expect(iterator.next()?.edges == [0, 2, 5])
                    #expect(iterator.next() == nil)
                } else {
                    #expect(saved.allPaths(to: 4, in: view).isEmpty)
                }
            }
            #expect(result == nil)
            #expect(reads == 7)
        }.value
    }

    @Test func cancellingTheSecondBFSBranchDiscardsTheFirstTie() async {
        await Task {
            let graph = Network()
            var reads = 0
            let result: Void? = try? graph.withTaskCancellation { view in
                let routes = view.allShortestPaths(
                    from: 0,
                    until: { vertex in
                        guard vertex == 4 else { return false }
                        graph.onEndpoint = {
                            reads += 1
                            if reads == 7 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                        return true
                    },
                    using: .bfs().recordingAllPredecessors()
                )
                #expect(routes.isEmpty)
            }
            #expect(result == nil)
            #expect(reads == 7)
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func aCancelledObserverCannotPublishTheNextLazyRoute() async {
            await Task {
                let graph = Network()
                var found = 0
                let result: Void? = try? graph.withTaskCancellation { view in
                    let strategy = DijkstraSearch<CancellableGraphView<Network>, UInt>(weight: .unit).recordingAllPredecessors()
                    let routes = view.shortestPathSequence(from: 0, to: 4, using: strategy).observing { event in
                        if case .pathFound = event {
                            found += 1
                            if found == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    }
                    let iterator = routes.makeIterator()
                    #expect(iterator.next() != nil)
                    #expect(iterator.next() == nil)
                }
                #expect(result == nil)
                #expect(found == 2)
            }.value
        }

        @Test(arguments: [1, 3])
        func cancellationFromAPathObserverDiscardsTheDijkstraResult(after limit: Int) async {
            await Task {
                let graph = Network()
                var found = 0
                let result: Void? = try? graph.withTaskCancellation { view in
                    let search = BacktrackingDijkstra(on: view, edgeWeight: .uniform(UInt(1)))
                    let routes = search.findAllShortestPaths(
                        from: 0,
                        to: 4,
                        observation: .init { event in
                            if case .pathFound = event {
                                found += 1
                                if found == limit { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                        }
                    )
                    #expect(routes.paths.isEmpty)
                    #expect(routes.optimalCost == nil)
                }
                #expect(result == nil)
                #expect(found == limit)
            }.value
        }
    #endif
}
