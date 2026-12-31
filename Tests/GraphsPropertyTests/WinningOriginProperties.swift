import GraphChecks
import Graphs
import PropertyBased
import Testing

@Suite(.replaySeed)
struct WinningOriginProperties {
    @Test func nearestRoutesMatchIndependentRootDistances() async {
        await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 1), GraphGen.vertex.array(of: 0 ... 5)) { spec, picks in
            check(spec, roots: picks.map { $0 % spec.vertexCount })
        }
    }

    @Test func originsShareSinglePassRowsButApplyTheirOwnRules() async {
        await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 1), GraphGen.vertex.array(of: 0 ... 5)) { spec, picks in
            let roots = picks.map { $0 % spec.vertexCount }
            let graph = SinglePassGraph(spec)
            // Only odd roots can use edges marked 1.
            let distances = graph.shortestDistances(
                fromAnyOf: roots,
                using: .bfs().allowingTraversal { step in
                    step.context.origin % 2 == 1 || spec.arcs[step.via].weight == 0
                }
            )
            var restricted = spec
            restricted.arcs.removeAll { $0.weight == 1 }
            let rows = Set(roots).map { ($0 % 2 == 1 ? spec : restricted).hops(from: $0) }
            for target in spec.vertices {
                let best = rows.compactMap { $0[target] }.min()
                #expect(distances[target] == best, "roots \(roots), target \(target), \(spec.debugDescription)")
            }
            #expect(!graph.reopened)
        }
    }

    // A direct offer competes with a two-edge route from the second root.
    // Vary both parallel edges independently to exercise ties and stale offers.
    @Test func competingRootsKeepTheWinningRoute() {
        for mask in 0 ..< 16 {
            let arcs = [(0, 3), (1, 2), (2, 3), (2, 3)].enumerated().map { bit, endpoints in
                Arc(source: endpoints.0, target: endpoints.1, weight: (mask >> bit) & 1)
            }
            let spec = GraphSpec(vertexCount: 5, arcs: arcs)
            check(spec, roots: [0, 1, 0])
            check(spec, roots: [1, 0, 1])
        }
    }

    private func check(_ spec: GraphSpec, roots: [Int]) {
        var hops = spec
        for index in hops.arcs.indices { hops.arcs[index].weight = 1 }
        check(Built(hops), roots: roots, using: .bfs())

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            let built = Built(spec)
            let weight = CostDefinition<AdjacencyList, Nonnegative<Int>>.nonnegative(built.capacity)
            check(built, roots: roots, using: .dijkstra(weight: weight))
            check(built, roots: roots, using: .uniformCostSearch(weight: weight))
            check(built, roots: roots, using: .dial(maximumEdgeWeight: 1, weight: built.capacity))
            check(built, roots: roots, using: .zeroOneBFS(weight: built.capacity))
        #endif
    }

    private func check<A: MultiSourceSearchAlgorithm>(_ built: Built, roots: [Int], using strategy: A)
    where A.Graph == AdjacencyList, A.Distance == Int {
        let spec = built.spec
        let rows = Set(roots).map { (root: $0, costs: spec.distances(from: $0)) }
        let sources = roots.map { built.vertices[$0] }
        let paths = built.graph.search(fromAnyOf: sources, using: strategy).settledPaths()
        var distances: [AdjacencyList.VertexDescriptor: Int] = [:]
        let complete = built.graph.shortestDistances(fromAnyOf: sources, storingIn: &distances.propertyMap, using: strategy)
        #expect(complete)
        for target in spec.vertices {
            let vertex = built.vertices[target]
            let best = rows.compactMap { $0.costs[target] }.min()
            let context: Comment = "\(A.self), roots \(roots), target \(target), \(spec.debugDescription)"
            #expect(distances[vertex] == best, context)
            #expect(paths.distance(to: vertex) == best, context)
            let origin = paths.origin(of: vertex).map(built.id)
            let path = paths.path(to: vertex)
            let predecessor = paths.predecessorEdge(of: vertex)
            guard let best else {
                #expect(origin == nil && path == nil && predecessor == nil, context)
                continue
            }
            // Any minimizing root may win a tie, but its edge sequence must realize the cost.
            guard let origin, let path else {
                Issue.record(context)
                continue
            }
            #expect(rows.contains { $0.root == origin && $0.costs[target] == best }, context)
            let cost = try? spec.walkCost(built.route(path), from: origin, to: target)
            #expect(cost == Double(best), context)
            #expect(predecessor == path.edges.last, context)
        }
    }
}
