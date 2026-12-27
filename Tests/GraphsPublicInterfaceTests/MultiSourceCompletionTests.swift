import Graphs
import Testing

struct MultiSourceCompletionTests {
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
