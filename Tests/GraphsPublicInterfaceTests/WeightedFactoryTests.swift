import Graphs
import Testing

// Type-check the same generic clients against the unavailable declarations.
#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    @available(*, unavailable)
#endif
struct WeightedFactoryTests {
    private func search<G: IncidenceGraph & EdgeValuedGraph>(_ graph: G)
    where G.VertexDescriptor == Int, G.Payload == UInt {
        var events = 0
        func count<Event>(_: Event) { events += 1 }
        let visits = graph.search(fromAnyOf: [0, 3], using: .uniformCostSearch(weight: .value).withinCost(1).observing(count))
        #expect(events == 0)
        #expect(visits.map(\.currentVertex).sorted() == [0, 1, 3])
        #expect(events > 0)

        let single = graph.search(from: 0, using: .dijkstra(weight: .value).withinCost(1))
        #expect(single.map(\.currentVertex) == [0, 1])
        let distances = Array(single.map { visit -> UInt in visit.settledDistance })
        #expect(distances == [0, 1])
    }

    private func distances<G: IncidenceGraph & EdgeValuedGraph>(_ graph: G)
    where G.VertexDescriptor == Int, G.Payload == UInt {
        var map = DictionaryPropertyMap<Int, UInt?>(defaultValue: nil)
        let complete = graph.shortestDistances(from: 0, storingIn: &map, using: .dijkstra(weight: .value).stoppingAfterExpanding(2))
        #expect(!complete)
        #expect([map[0], map[1], map[2], map[3]] == [0, 1, nil, nil])
        var nearest = DictionaryPropertyMap<Int, UInt?>(defaultValue: nil)
        graph.shortestDistances(
            fromAnyOf: [0, 3],
            storingIn: &nearest,
            using: .uniformCostSearch(weight: .value)
        )
        #expect([nearest[0], nearest[1], nearest[2], nearest[3]] == [0, 1, 2, 0])
        let distance = graph.shortestDistance(from: 0, to: 2, using: .uniformCostSearch(weight: .value))
        #expect(distance == 2)
    }

    private func rows<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(_ graph: G)
    where G.VertexDescriptor == Int, G.Payload == UInt {
        let row = graph.shortestPaths(from: 0, using: .uniformCostSearch(weight: .value))
        #expect(row.distance(to: 2) == .finite(2))
        #expect(row.distance(to: 3) == .infinite)
        let pairs = graph.shortestPathsForAllPairs(using: .dijkstra(weight: .value).allPairs())
        #expect(pairs.distance(from: 0, to: 2) == row.distance(to: 2))
        #expect(pairs.distance(from: 3, to: 0) == .infinite)
    }

    private func goals<G: IncidenceGraph & EdgeValuedGraph>(_ graph: G)
    where G.VertexDescriptor == Int, G.Payload == UInt {
        let goal = { (vertex: Int) in vertex == 2 }
        let first = graph.shortestPath(from: 0, until: goal, using: .dijkstra(weight: .value))
        let second = graph.shortestPath(from: 0, until: goal, using: .uniformCostSearch(weight: .value))
        #expect(first?.vertices == [0, 1, 2])
        #expect(second?.vertices == first?.vertices)
        let heuristic = graph.shortestPath(from: 0, until: goal, using: .aStar(weight: .value, heuristic: .uniform(0)))
        let custom = graph.shortestPath(from: 0, until: goal, using: .aStar(weight: .value, heuristic: .uniform(UInt.zero), calculateTotalCost: +))
        #expect(heuristic?.vertices == first?.vertices)
        #expect(custom?.vertices == first?.vertices)
        let routes = graph.allShortestPaths(from: 0, until: goal, using: .dijkstra(weight: .value).recordingAllPredecessors())
        let alternatives = graph.allShortestPaths(from: 0, until: goal, using: .uniformCostSearch(weight: .value).recordingAllPredecessors())
        let direct = graph.allShortestPaths(from: 0, until: goal, using: .backtrackingDijkstra(weight: .value))
        let hops = graph.allShortestPaths(from: 0, until: goal, using: .bfs().recordingAllPredecessors())
        #expect(direct.map(\.vertices) == routes.map(\.vertices))
        #expect(hops.map(\.vertices) == routes.map(\.vertices))
        #expect(routes.map(\.vertices) == [[0, 1, 2]])
        #expect(alternatives.map(\.vertices) == routes.map(\.vertices))
    }

    private func bounded<G: IncidenceGraph & EdgeValuedGraph>(_ graph: G)
    where G.VertexDescriptor == Int, G.Payload == Int {
        let goal = { (vertex: Int) in vertex == 2 }
        let buckets = graph.shortestPath(from: 0, until: goal, using: .dial(maximumEdgeWeight: 1, weight: .value))
        let deque = graph.shortestPath(from: 0, until: goal, using: .zeroOneBFS(weight: .value))
        #expect(buckets?.vertices == [0, 1, 2])
        #expect(deque?.vertices == buckets?.vertices)
        let path = graph.shortestPath(from: 0, until: goal, using: .dijkstra(weight: .nonnegative(.value)).withinCost(1))
        let search = graph.search(from: 0, using: .aStar(weight: .nonnegative(.value), heuristic: .uniform(0)).withinCost(1))
        #expect(path?.vertices == buckets?.vertices)
        #expect(search.map(\.currentVertex) == [0, 1, 2])
        let routes = graph.allShortestPaths(from: 0, until: goal, using: .dial(maximumEdgeWeight: 1, weight: .value).recordingAllPredecessors())
        let alternatives = graph.allShortestPaths(from: 0, until: goal, using: .zeroOneBFS(weight: .value).recordingAllPredecessors())
        #expect(routes.map(\.vertices) == [[0, 1, 2]])
        #expect(alternatives.map(\.vertices) == routes.map(\.vertices))
        var map = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        graph.shortestDistances(fromAnyOf: [0, 3], storingIn: &map, using: .dial(maximumEdgeWeight: 1, weight: .value))
        #expect([map[0], map[1], map[2], map[3]] == [0, 0, 1, 0])
        let visits = graph.search(fromAnyOf: [0, 3], using: .zeroOneBFS(weight: .value))
        #expect(visits.map(\.currentVertex).sorted() == [0, 1, 2, 3])
        #expect(visits.allSatisfy { map[$0.currentVertex] == $0.settledDistance })
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightedClients() {
            let graph = WeightedGraph<Int, UInt>(vertices: [0, 1, 2, 3]) {
                (0, 1, 1)
                (1, 2, 1)
            }
            search(graph)
            distances(graph)
            rows(graph)
            goals(graph)
        }

        @Test func boundedIntegerClients() {
            bounded(
                WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3]) {
                    (0, 1, 0)
                    (1, 2, 1)
                }
            )
        }
    #endif
}
