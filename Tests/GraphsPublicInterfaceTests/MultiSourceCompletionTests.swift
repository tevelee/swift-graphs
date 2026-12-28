import Graphs
import Testing

struct MultiSourceCompletionTests {
    @Test func savedWritersSupportBothReturnTypes() {
        typealias Network = WeightedGraph<Int, Int>
        typealias Hops = DictionaryPropertyMap<Int, Int?>
        let routes = Network { (0, 1, 1) }
        let write: ([Int], inout Hops, BreadthFirstSearch<Network>) -> Void = routes.shortestDistances(fromAnyOf:storingIn:using:)
        let check: ([Int], inout Hops, BreadthFirstSearch<Network>) -> Bool = routes.shortestDistances(fromAnyOf:storingIn:using:)
        var saved = Hops(defaultValue: nil)
        var complete = Hops(defaultValue: nil)
        write([0], &saved, .bfs())
        #expect(check([0], &complete, .bfs()))
        #expect(saved[1] == 1)
        #expect(complete[1] == saved[1])
    }

    @Test func cancellationScopeReturnsTheSearchCompletionFlag() throws {
        let roads = InlineGraph(edges: [(0, 1), (1, 2)])
        var hops: [Int: Int] = [:]
        let complete = try roads.withTaskCancellation { graph in
            graph.shortestDistances(
                fromAnyOf: [0],
                storingIn: &hops.propertyMap,
                using: .bfs().stoppingAfterExpanding(1)
            )
        }
        #expect(!complete)
        #expect(hops == [0: 0])
    }

    @Test func aWorkLimitKeepsSettledDistancesWithoutReplayingTheSearch() {
        let routes = InlineGraph(edges: [(0, 1), (2, 1), (1, 3)])
        var examined: [Int] = []
        var hops: [Int: Int] = [:]
        let complete = routes.shortestDistances(
            fromAnyOf: [0, 2, 0],
            storingIn: &hops.propertyMap,
            using: .bfs().stoppingAfterExpanding(2).observing(.vertexExamined) { examined.append($0) }
        )
        #expect(!complete)
        #expect(examined == [0, 2])
        #expect(hops == [0: 0, 2: 0])

        hops.removeAll()
        let exact = routes.shortestDistances(fromAnyOf: [0, 2], storingIn: &hops.propertyMap, using: .bfs().stoppingAfterExpanding(4))
        #expect(exact)
        #expect(hops == [0: 0, 2: 0, 1: 1, 3: 2])
    }

    @Test func discoveryLimitCanDrainTheQueueWithoutExaminingItsEdges() {
        let routes = InlineGraph(edges: [(0, 1), (2, 3)])
        var hops = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        let limited = routes.shortestDistances(fromAnyOf: [0, 2], storingIn: &hops, using: .bfs().stoppingAfterDiscovering(2))
        #expect(!limited)
        #expect(hops[0] == 0 && hops[2] == 0 && hops[1] == nil)

        hops.removeAll()
        let restricted = routes.shortestDistances(fromAnyOf: [0, 2], storingIn: &hops, using: .bfs().withinHops(0))
        #expect(restricted)
        #expect(hops[0] == 0 && hops[2] == 0 && hops[1] == nil)
    }

    @Test func contextualSearchTracksPendingWorkForEachOrigin() {
        let routes = InlineGraph(edges: [(0, 2), (1, 2), (2, 3)])
        let strategy = routes.searchStrategy(.bfs().allowingTraversal { step in step.to != 3 || step.context.origin == 0 })
        var hops: [Int: Int] = [:]
        let partial = routes.shortestDistances(fromAnyOf: [0, 1], storingIn: &hops.propertyMap, using: strategy.stoppingAfterExpanding(3))
        #expect(!partial)
        #expect(hops == [0: 0, 1: 0, 2: 1])
        hops.removeAll()
        let complete = routes.shortestDistances(fromAnyOf: [0, 1], storingIn: &hops.propertyMap, using: strategy)
        #expect(complete)
        #expect(hops[3] == 2)
    }

    @Test func emptySourcesAndAnUnstartedSearchHaveDifferentCompletion() {
        let routes = InlineGraph(edges: [(0, 1)])
        var hops: [Int: Int] = [:]
        let strategy = routes.searchStrategy(.bfs().stoppingAfterExpanding(0))
        let empty = routes.shortestDistances(fromAnyOf: [], storingIn: &hops.propertyMap, using: strategy)
        let unstarted = routes.shortestDistances(fromAnyOf: [0], storingIn: &hops.propertyMap, using: strategy)
        #expect(empty)
        #expect(!unstarted)
        #expect(hops.isEmpty)
    }

    @Test func cancellationDuringTheLastMapWriteStillInterruptsTheQuery() async throws {
        struct Labels: MutablePropertyMap {
            var values: [Int: Int] = [:]
            subscript(key: Int) -> Int? {
                get { values[key] }
                set {
                    values[key] = newValue
                    if key == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                }
            }
        }
        let routes = try InlineGraph(edges: [(0, 1)]).withTaskCancellation { $0 }
        await Task {
            var labels = Labels()
            let complete = routes.shortestDistances(fromAnyOf: [0], storingIn: &labels, using: .bfs())
            #expect(!complete)
            #expect(labels.values == [0: 0, 1: 1])
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func staleHeapEntriesDoNotMakeACompleteRowLookPartial() {
            typealias Network = WeightedGraph<Int, UInt>
            let roads = Network {
                (0, 1, 9)
                (2, 1, 1)
            }
            func check(_ strategy: some MultiSourceSearchAlgorithm<Network, UInt>, complete: Bool) {
                var costs: [Int: UInt] = [:]
                let finished = roads.shortestDistances(fromAnyOf: [0, 2], storingIn: &costs.propertyMap, using: strategy)
                #expect(finished == complete)
                #expect(costs == (complete ? [0: 0, 2: 0, 1: 1] : [0: 0, 2: 0]))
            }
            check(.dijkstra(weight: .value).stoppingAfterExpanding(2), complete: false)
            check(.dijkstra(weight: .value).stoppingAfterExpanding(3), complete: true)
            check(.uniformCostSearch(weight: .value).stoppingAfterExpanding(2), complete: false)
            check(.uniformCostSearch(weight: .value).stoppingAfterExpanding(3), complete: true)
        }
    #endif
}

extension MultiSourceCompletionTests {
    @Test func aCustomStrategyDistinguishesEmptyAndInterruptedStarts() {
        let routes = OneStart.Graph(edges: [(0, 1)])
        for enabled in [false, true] {
            for roots in [[], [0]] {
                var receivedIterator: [Bool] = []
                let strategy = OneStart(enabled: enabled) { receivedIterator.append($0) }
                var hops: [Int: Int] = [:]
                let complete = routes.shortestDistances(fromAnyOf: roots, storingIn: &hops.propertyMap, using: strategy)
                #expect(complete == (enabled || roots.isEmpty))
                #expect(receivedIterator == [enabled && !roots.isEmpty])
                #expect(hops == (enabled && !roots.isEmpty ? [0: 0, 1: 1] : [:]))

                // Ordinary iteration never requests a completion report.
                _ = Array(routes.search(fromAnyOf: roots, using: strategy))
                #expect(receivedIterator.count == 1)
            }
        }
    }

    @Test func aClientStrategyCanStopAtAMatchingVisitWithoutACompletionReport() {
        let routes = OneStart.Graph(edges: [(0, 1), (1, 2)])
        let strategy = OneStart(enabled: true) { _ in Issue.record("A goal query asked about exhaustion") }
        var tested: [Int] = []
        func matches(_ vertex: Int) -> Bool {
            tested.append(vertex)
            return vertex == 1
        }
        let path = routes.shortestPath(fromAnyOf: [0], until: matches, using: strategy)
        #expect(path?.vertices == [0, 1])
        #expect(tested == [0, 1])
        tested.removeAll()
        #expect(routes.shortestDistance(fromAnyOf: [0], until: matches, using: strategy) == 1)
        #expect(tested == [0, 1])
    }

    @Test func aMultiSourceOnlyStrategySupportsObservation() {
        let routes = OneStart.Graph(edges: [(0, 1)])
        var discovered: [Int] = []
        let strategy = OneStart(enabled: true) { _ in }
        typealias Observed = ObservedAlgorithm<OneStart>
        let observed = strategy.observing(.vertexDiscovered) { discovered.append($0) }
        let visits: MultiSourceVisits<Observed.OriginSearchSequence, Observed.OriginDistance> = routes.search(fromAnyOf: [0], using: observed)
        #expect(discovered.isEmpty)
        #expect(visits.map(\.currentVertex) == [0, 1])
        #expect(discovered == [0, 1])
    }

    private struct OneStart: MultiSourceSearchAlgorithm {
        typealias Graph = InlineGraph<Int, SimpleEdge<Int>>
        typealias SearchSequence = BreadthFirstSearchVisits<Graph>
        typealias Event = SearchSequence.Event
        typealias Distance = Int
        let base = BreadthFirstSearch<Graph>()
        let enabled: Bool
        let report: (Bool) -> Void

        func search(fromAnyOf sources: [Int], in graph: Graph, observation: AlgorithmObservation<Event>?) -> MultiSourceVisits<SearchSequence, Int> {
            precondition(sources.count <= 1)
            return .init(
                searchedGraph: graph,
                start: { later in
                    guard enabled, let first = sources.first else { return nil }
                    return base.search(from: first, in: graph, observation: observation).makeIterator(observation: later)
                },
                distance: { Int($0.depth()) },
                isComplete: { iterator in
                    report(iterator != nil)
                    return sources.isEmpty || iterator != nil
                }
            )
        }
    }
}
