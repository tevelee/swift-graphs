import GraphChecks
import Graphs
import PropertyBased
import Testing

@Suite(.replaySeed)
struct RepeatedSourceProperties {
    @Test func overlappingTraversalsRespectEachRootsHopLimit() async {
        await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex.array(of: 0 ... 5)) { spec, picks in
            let roots = picks.map { $0 % spec.vertexCount }
            let rows = Set(roots).map { spec.hops(from: $0) }
            let expected = Set(spec.vertices.filter { vertex in rows.contains { ($0[vertex] ?? .max) <= 2 } })
            func check(_ traversal: some TraversalAlgorithm<SinglePassGraph>) {
                let graph = SinglePassGraph(spec)
                let reached = graph.reachableVertices(fromAnyOf: roots, using: traversal)
                #expect(reached == expected, "roots \(roots), \(spec.debugDescription)")
                #expect(!graph.reopened)
            }
            check(.bfs().withinHops(2))
            check(.dfs().withinDepth(2, revisiting: .whenShallower))
            check(.iterativelyDeepeningDFS(maxDepth: 2))
        }
    }

    @Test func streamedRowsProduceCompleteTables() async {
        await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
            let unit = GraphSpec(
                vertexCount: spec.vertexCount,
                arcs: spec.arcs.map { Arc(source: $0.source, target: $0.target, weight: 1) }
            )
            let bfs = SinglePassGraph(unit)
            check(bfs.shortestPathsForAllPairs(using: .bfs().allPairs()), in: bfs, expected: unit.hops)

            #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                let weighted = SinglePassGraph(spec)
                let strategy = Dijkstra<SinglePassGraph, Nonnegative<Int>>(weight: .edge { Nonnegative(spec.arcs[$0].weight) })
                check(weighted.shortestPathsForAllPairs(using: strategy.allPairs()), in: weighted, expected: spec.distances)
            #endif
        }
    }

    private func check(_ table: AllPairsShortestPaths<Int, Int, Int>, in graph: SinglePassGraph, expected: (Int) -> [Int?]) {
        let spec = graph.spec
        #expect(table.distances.count == spec.vertexCount)
        for source in spec.vertices {
            let distances = expected(source)
            let row = table.shortestPaths(from: source)
            #expect(row?.source == source)
            #expect(row?.isComplete == true)
            for target in spec.vertices {
                let cost = distances[target].map(Cost.finite) ?? .infinite
                #expect(table.distance(from: source, to: target) == cost)
                #expect(row?.distance(to: target) == cost)
                let path = table.path(from: source, to: target, in: graph)
                #expect(row?.path(to: target, in: graph)?.edges == path?.edges)
                let route = path.map { Route(source: $0.source, destination: $0.destination, vertices: $0.vertices, edges: $0.edges) }
                do {
                    try spec.validateShortestPath(route, from: source, to: target, optimum: distances[target].map(Double.init))
                } catch {
                    Issue.record("\(source)→\(target): \(error)")
                }
            }
        }
        #expect(!graph.reopened)
    }
}
