import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func boundedFrontiersShareSettledPathsAndSkipStaleOffers() {
        let graph = WeightedGraph<Int, Int>(vertices: [4]) {
            (0, 1, 1)
            (0, 2, 0)
            (2, 1, 0)
            (1, 3, 1)
            (2, 0, 0)
        }
        let visits = graph.search(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .value))
        #expect(visits.map(\.currentVertex) == [0, 2, 1, 3])
        #expect(visits.settledPaths().path(to: 3)?.vertices == [0, 2, 1, 3])
        #expect(graph.shortestPath(from: 0, to: 3, using: .dial(maximumEdgeWeight: 1, weight: .value))?.vertices == [0, 2, 1, 3])
        #expect(graph.shortestDistance(from: 0, to: 1, using: .dial(maximumEdgeWeight: 1, weight: .value)) == 0)
        #expect(graph.shortestPaths(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .value)).distance(to: 4) == .infinite)
        #expect(graph.shortestDistances(from: 0, using: .zeroOneBFS(weight: .value)) == [0: 0, 1: 0, 2: 0, 3: 1])
        #expect(graph.search(from: 0, using: .zeroOneBFS(weight: .value)).map(\.currentVertex) == [0, 2, 1, 3])
        #expect(graph.shortestPath(from: 0, until: { $0 == 1 }, using: .zeroOneBFS(weight: .value))?.vertices == [0, 2, 1])
    }

    @Test func storedCostsAreReadOnlyUntilTheGoalSettles() {
        final class Chain: IncidenceGraph, EdgeValuedGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            typealias Payload = UInt8

            var reads: [Int] = []

            func outgoingEdges(of vertex: Int) -> [Int] { vertex < 3 ? [vertex] : [] }
            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? { edge + 1 }

            subscript(edge: Int) -> UInt8 {
                reads.append(edge)
                return edge == 1 ? 1 : 0
            }
        }

        for strategy: Dial<Chain> in [.dial(maximumEdgeWeight: 1), .zeroOneBFS()] {
            let graph = Chain()
            let distance = graph.shortestDistance(from: 0, to: 2, using: strategy)
            #expect(distance == 1)
            #expect(graph.reads == [0, 1])
        }
    }

    @Test func dialWrapsBucketsAndStopsOnTheFirstGoal() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 3)
            (0, 2, 1)
            (2, 1, 1)
            (1, 3, 3)
            (3, 4, 3)
        }
        var seen: [Int] = []
        let distance = graph.shortestDistance(
            from: 0,
            until: { $0 == 1 },
            using: .dial(maximumEdgeWeight: 3, weight: .value).observing(.vertexExamined) { seen.append($0) }
        )
        #expect(distance == 2)
        #expect(seen == [0, 2, 1])
        #expect(graph.shortestDistances(from: 0, using: .dial(maximumEdgeWeight: 3, weight: .value))[4] == 8)
        #expect(graph.shortestPathsForAllPairs(using: .dial(maximumEdgeWeight: 3, weight: .value).allPairs()).distance(from: 0, to: 4) == .finite(8))
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// All 3^6 directed graphs on three vertices with absent, free or unit-cost edges.
    @Test func binaryFrontiersAgreeWithDirectAndTwoStepRoutes() {
        let vertices = [0, 1, 2]
        for mask in 0 ..< 729 {
            var graph = WeightedGraph<Int, Int>(vertices: vertices) {}
            var choices = mask
            var cost = Array(repeating: Array(repeating: 3, count: 3), count: 3)
            for u in vertices {
                cost[u][u] = 0
                for v in vertices where u != v {
                    let digit = choices % 3
                    choices /= 3
                    guard digit > 0 else { continue }
                    cost[u][v] = digit - 1
                    graph.addEdge(from: u, to: v, value: digit - 1)
                }
            }
            // Every minimum has a simple representative with at most one intermediate vertex.
            let expected = vertices.map { v in min(cost[0][v], cost[0][1] + cost[1][v], cost[0][2] + cost[2][v]) }
            let dial = graph.shortestDistances(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .value))
            let binary = graph.search(from: 0, using: .zeroOneBFS(weight: .value)).settledPaths()
            let nearest = graph.shortestDistances(fromAnyOf: [0, 1], using: .dijkstra(weight: .nonnegative(.value)))
            let trees = [
                graph.searchTree(from: 0, using: .dijkstra(weight: .nonnegative(.value))),
                graph.searchTree(from: 0, using: .uniformCostSearch(weight: .nonnegative(.value))),
                graph.searchTree(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .value)),
                graph.searchTree(from: 0, using: .zeroOneBFS(weight: .value)),
            ]
            for candidate in trees {
                guard let tree = candidate else {
                    Issue.record("Missing search tree for graph \(mask)")
                    continue
                }
                var totals = [tree.root: 0]
                for edge in tree.edges() {
                    let parent = tree.source(of: edge)!
                    totals[tree.destination(of: edge)!] = totals[parent]! + graph[edge]
                }
                #expect(vertices.map { totals[$0, default: 3] } == expected, "graph \(mask)")
            }
            var routes = Set<[Int]>()
            if expected[2] < 3 {
                if cost[0][2] == expected[2] { routes.insert([0, 2]) }
                if cost[0][1] + cost[1][2] == expected[2] { routes.insert([0, 1, 2]) }
            }
            let viaBuckets = graph.allShortestPaths(from: 0, to: 2, using: .dial(maximumEdgeWeight: 1, weight: .value).recordingAllPredecessors())
            let viaDeque = graph.allShortestPaths(from: 0, to: 2, using: .zeroOneBFS(weight: .value).recordingAllPredecessors())
            #expect(Set(viaBuckets.map(\.vertices)) == routes)
            #expect(Set(viaDeque.map(\.vertices)) == routes)
            let saved = [
                graph.shortestPaths(from: 0, using: .zeroOneBFS(weight: .value).recordingAllPredecessors()),
                graph.shortestPaths(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .value).recordingAllPredecessors()),
                graph.shortestPaths(from: 0, using: .dijkstra(weight: .nonnegative(.value)).recordingAllPredecessors()),
                graph.shortestPaths(from: 0, using: .uniformCostSearch(weight: .nonnegative(.value)).recordingAllPredecessors()),
            ]
            for row in saved {
                #expect(Set(row.allPaths(to: 2, in: graph).map(\.vertices)) == routes)
                #expect(row.path(to: 2, in: graph).map { routes.contains($0.vertices) } ?? routes.isEmpty)
                for v in [1, 2] {
                    let parents = vertices.filter { u in
                        u != v && expected[v] < 3 && expected[u] + cost[u][v] == expected[v]
                    }
                    #expect(row.predecessors[v, default: []].compactMap { graph.source(of: $0) }.sorted() == parents)
                }
            }
            for v in vertices {
                let single = expected[v] < 3 ? expected[v] : nil
                let either = min(expected[v], cost[1][v])
                #expect(dial[v] == single, "graph \(mask), vertex \(v)")
                #expect(binary.distance(to: v) == single, "graph \(mask), vertex \(v)")
                #expect(nearest[v] == (either < 3 ? either : nil), "graph \(mask), vertex \(v)")
            }
        }
    }
#endif
