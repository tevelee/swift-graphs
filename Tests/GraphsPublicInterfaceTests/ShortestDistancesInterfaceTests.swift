import Graphs
import Testing

struct ShortestDistancesInterfaceTests {
    @Test func observedDistancesKeepTheirTypesAcrossTraits() {
        typealias Network = WeightedGraph<Int, UInt>
        let graph = Network {
            (0, 1, 2)
            (1, 2, 3)
            (0, 2, 9)
        }

        let bfs = BreadthFirstSearch<Network>().observing { _ in }
        let hops: ObservedAlgorithm<BreadthFirstSearch<Network>>.Distance? = graph.shortestDistance(from: 0, to: 2, using: bfs)
        #expect(hops == 1)

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            let dijkstra = Dijkstra<Network, UInt>(weight: .value).observing { _ in }
            let costs: [Int: ObservedAlgorithm<Dijkstra<Network, UInt>>.Distance] = graph.shortestDistances(from: 0, using: dijkstra)
            #expect(costs[2] == 5)
        #endif

        #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
            func best<A: AnytimePathAlgorithm>(using strategy: A) -> A.Distance? where A.Graph == Network {
                graph.pathSolutions(from: 0, to: 2, using: strategy).map(\.cost).last
            }

            typealias Search = AnytimeAStar<Network, UInt>
            let search: Search = .anytimeAStar(weight: .value, heuristic: .uniform(0))
            let cost: ObservedAlgorithm<Search>.SolutionDistance? = best(using: search.observing { _ in })
            #expect(cost == 5)
        #endif
    }

    @Test func observedRowAndGoalQueriesHaveUnambiguousCosts() {
        typealias Network = WeightedGraph<Int, UInt>
        let graph = Network { (0, 1, 7) }

        func row<A: ShortestDistancesAlgorithm>(using strategy: ObservedAlgorithm<A>) -> [Int: ObservedAlgorithm<A>.Distance]
        where A.Graph == Network {
            graph.shortestDistances(from: 0, using: strategy)
        }

        let bfs = BreadthFirstSearch<Network>().observing { _ in }
        #expect(row(using: bfs) == [0: 0, 1: 1])

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            typealias Search = AStar<Network, UInt, UInt, UInt>
            let search: Search = .aStar(weight: .value, heuristic: .uniform(0))
            let cost: ObservedAlgorithm<Search>.GoalDistance? = graph.shortestDistance(from: 0, to: 1, using: search.observing { _ in })
            #expect(cost == 7)
        #endif
    }

    /// A client search with its own visit type that explores only direct neighbors.
    private struct OneHopSearch<G: IncidenceGraph>: SearchAlgorithm where G.VertexDescriptor: Hashable {
        typealias Graph = G
        typealias Event = G.VertexDescriptor

        struct Visit: BreadthFirstVisit {
            let currentVertex: G.VertexDescriptor
            let edgeCount: Int
            func depth() -> Int { edgeCount }
        }

        func search(from source: G.VertexDescriptor, in graph: G, observation: AlgorithmObservation<Event>?) -> [Visit] {
            var visits = [Visit(currentVertex: source, edgeCount: 0)]
            var reached: Set<G.VertexDescriptor> = [source]
            observation?.receive(source)
            for vertex in graph.successors(of: source) where reached.insert(vertex).inserted {
                visits.append(.init(currentVertex: vertex, edgeCount: 1))
                observation?.receive(vertex)
            }
            return visits
        }
    }

    @Test func clientBreadthFirstVisitsCanRecordDepthsInAMap() {
        let graph = LazyIncidenceGraph { (vertex: Int) in [vertex, vertex + 1] }
        var seen: [Int] = []
        var distances = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        graph.search(from: 4, using: OneHopSearch().observing { seen.append($0) }).recordDepths(in: &distances)
        #expect([distances[4], distances[5], distances[6]] == [0, 1, nil])
        #expect(seen == [4, 5])
        let visits = graph.search(from: 4, using: OneHopSearch())
        #expect(visits.first { $0.currentVertex == 5 }?.depth() == 1)
        #expect(visits.first { $0.currentVertex == 6 }?.depth() == nil)
    }

    @Test func cancelledDistanceScanStopsBeforeResolvingTheNextDestination() async {
        final class Routes: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var lookups = 0

            func outgoingEdges(of vertex: Int) -> some Sequence<Int> {
                (vertex == 0 ? [1, 2] : []).lazy.map { edge in
                    if edge == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                    return edge
                }
            }

            func destination(of edge: Int) -> Int? {
                lookups += 1
                return edge
            }

            func source(of edge: Int) -> Int? { 0 }
            func outDegree(of vertex: Int) -> Int { vertex == 0 ? 2 : 0 }
        }

        let lookups = await Task {
            let graph = Routes()
            _ = try? graph.withTaskCancellation { $0.unweightedDistance(from: 0, to: 2) }
            return graph.lookups
        }.value
        #expect(lookups == 1)
    }

    @Test func pointQueryRecordsOnlyVerticesDiscoveredBeforeItStops() {
        let routes = InlineGraph(edges: [(0, 1), (1, 2)])
        var distances = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        #expect(routes.unweightedDistance(from: 0, to: 1, storingIn: &distances) == 1)
        #expect([0, 1, 2].map { distances[$0] } == [0, 1, nil])

        var sameVertex = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        #expect(routes.unweightedDistance(from: 2, to: 2, storingIn: &sameVertex) == 0)
        #expect(sameVertex[2] == 0)
    }

    @Test func anInoutClientStrategyAlsoReturnsMaps() {
        struct OneHopDistances: ShortestDistancesAlgorithm {
            typealias Graph = InlineGraph<Int, SimpleEdge<Int>>
            typealias Distance = Int
            typealias Event = Int

            func shortestDistances<Map: MutablePropertyMap<Int, Int?>>(
                from source: Int,
                in graph: Graph,
                storingIn distances: inout Map,
                observation: AlgorithmObservation<Int>?
            ) -> Bool {
                distances[source] = 0
                for vertex in graph.successors(of: source) {
                    distances[vertex] = 1
                    observation?.receive(vertex)
                }
                return false
            }
        }

        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        var distances = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        var reached: [Int] = []
        let strategy = OneHopDistances().observing { reached.append($0) }
        let complete = graph.shortestDistances(from: 0, storingIn: &distances, using: strategy)
        #expect(!complete)
        #expect(graph.shortestDistances(from: 0, using: OneHopDistances()) == [0: 0, 1: 1])
        #expect([0, 1, 2].map { distances[$0] } == [0, 1, nil])
        #expect(reached == [1])
    }

    @Test func aPointQueryConsumesOnlyTheRequiredBreadthFirstVisits() {
        let graph = LazyIncidenceGraph { (vertex: Int) in [vertex + 1] }
        var seen: [Int] = []
        let distance = graph.shortestDistance(from: 0, to: 2, using: .bfs().observing(.vertexExamined) { seen.append($0) })
        #expect(distance == 2)
        #expect(seen == [0, 1, 2])
    }

    @Test func breadthFirstDistancesReuseTheTraversalPolicyAndForwardObservations() {
        let edges = [0: [1, 2], 1: [2], 2: [0]]
        let graph = LazyIncidenceGraph { (vertex: Int) in edges[vertex, default: []] }
        var seen: [Int] = []
        let distances = graph.shortestDistances(
            from: 0,
            using: .bfs().allowingTraversal { $0.from != 0 || $0.to != 2 }
                .observing(.vertexExamined) { seen.append($0) }
        )
        #expect(distances == [0: 0, 1: 1, 2: 2])
        #expect(seen == [0, 1, 2])
        #expect(graph.shortestDistances(from: 0, using: .bfs()) == [0: 0, 1: 1, 2: 1])
    }

    @Test func concreteStrategiesCanStillUseTheirExistingFactories() {
        typealias Routes = InlineGraph<String, SimpleEdge<String>>
        let graph = Routes(edges: [("A", "B")])
        let breadthFirst: BreadthFirstSearch<Routes> = .bfs()
        #expect(graph.shortestDistance(from: "A", to: "B", using: breadthFirst) == 1)
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            let dijkstra: Dijkstra<Routes, Nonnegative<Double>> = .dijkstra(weight: .nonnegative(.uniform(0.5)))
            #expect(graph.shortestDistances(from: "A", using: dijkstra) == ["A": 0, "B": 0.5])
        #endif
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func theSameIntegerCostAndCallerWorkWithBucketsAndAPriorityQueue() {
            typealias Routes = InlineGraph<String, SimpleEdge<String>>
            let graph = Routes(edges: [("A", "A"), ("A", "B"), ("A", "C"), ("B", "D"), ("C", "B")])
            func distances<G: IncidenceGraph>(in graph: G, using strategy: some ShortestDistancesAlgorithm<G, Int>) -> [String: Int]
            where G.VertexDescriptor == String {
                graph.shortestDistances(from: "A", using: strategy)
            }
            let weight = CostDefinition<Routes, Int> { edge, _ in
                edge.source == "A" && edge.destination == "B" ? 4 : 1
            }
            let expected = ["A": 0, "C": 1, "B": 2, "D": 3]
            var settled: [String] = []
            var improvements: [Int] = []
            let dialDistances = distances(
                in: graph,
                using: .dial(maximumEdgeWeight: 4, weight: weight)
                    .observing(.vertexExamined) { settled.append($0) }
                    .observing(.edgeRelaxed) { improvements.append($0.newCost) }
            )
            #expect(dialDistances == expected)
            #expect(settled == ["A", "C", "B", "D"])
            #expect(improvements == [4, 1, 2, 3])
            #expect(distances(in: graph, using: .dijkstra(weight: .nonnegative(weight))) == expected)
        }

        @Test func dijkstraAcceptsNonnegativeAdditiveDomainCosts() {
            struct Minutes: Comparable, AdditiveArithmetic {
                let value: Int
                static let zero = Self(value: 0)
                static func < (lhs: Self, rhs: Self) -> Bool { lhs.value < rhs.value }
                static func + (lhs: Self, rhs: Self) -> Self { Self(value: lhs.value + rhs.value) }
                static func - (lhs: Self, rhs: Self) -> Self { Self(value: lhs.value - rhs.value) }
            }
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let times = graph.shortestDistances(from: 0, using: .dijkstra(weight: .nonnegative(.uniform(Minutes(value: 3)))))
            #expect(times == [0: .zero, 1: Minutes(value: 3), 2: Minutes(value: 6)])
        }

        private struct Station {
            let index: Int
        }

        private struct StationMap: MutablePropertyMap {
            var entries = [Int?](repeating: nil, count: 4)
            var writes: [Int?] = []

            subscript(station: Station) -> Int? {
                get { entries[station.index] }
                set {
                    entries[station.index] = newValue
                    writes.append(newValue)
                }
            }
        }

        @Test func dijkstraRelaxesIntoTheSuppliedMapAndSkipsStaleEntries() {
            let graph = LazyIncidenceGraph { (station: Station) in
                let neighbors = [[1, 2], [1], [1], []]
                return neighbors[station.index].map(Station.init(index:))
            }
            var settled: [Int] = []
            var distances = StationMap()
            graph.shortestDistances(
                from: Station(index: 0),
                storingIn: &distances,
                using: .dijkstra(
                    weight: .nonnegative(
                        .init { edge, _ in
                            switch (edge.source.index, edge.destination.index) {
                                case (0, 1): 8
                                case (0, 2): 2
                                case (1, 1): 0
                                default: 1
                            }
                        }
                    )
                ).observing(.vertexExamined) { settled.append($0.index) }
            )
            #expect(distances.entries == [0, 3, 2, nil])
            #expect(distances.writes == [0, 8, 2, 3])
            #expect(settled == [0, 2, 1])
        }

        @Test func dialUsesTheSuppliedStorageWithNonHashableVertices() {
            let graph = LazyIncidenceGraph { (station: Station) in
                station.index < 2 ? [Station(index: station.index + 1)] : []
            }
            var distances = StationMap()
            graph.shortestDistances(
                from: Station(index: 0),
                storingIn: &distances,
                using: .dial(maximumEdgeWeight: 1, weight: .uniform(1))
            )
            #expect(distances.entries == [0, 1, 2, nil])
        }
    #endif
}
