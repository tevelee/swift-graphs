#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import PropertyBased
    import Testing

    @Suite(.replaySeed)
    struct SignedRouteProperties {
        @Test func signedAllPairsMatchTravelOrder() async {
            let extras = GraphGen.graph(edges: 0 ... 10, weights: -3 ... 3, loops: false)
            await propertyCheck(count: iterations, input: extras, GraphGen.keys, Gen.int(in: -900 ... 900)) { extra, keys, exponent in
                // Orient extra edges by vertex ID to allow signed costs without negative cycles.
                // Insert vertices independently so the intermediate order can group either suffix first.
                let arcs =
                    [
                        Arc(source: 0, target: 1, weight: 3),
                        Arc(source: 1, target: 2, weight: 1),
                        Arc(source: 2, target: 3, weight: -3),
                        Arc(source: 0, target: 3, weight: 1),
                    ]
                    + extra.arcs.map {
                        Arc(source: min($0.source, $0.target), target: max($0.source, $0.target), weight: $0.weight)
                    }
                let spec = GraphSpec(vertexCount: max(4, extra.vertexCount), arcs: arcs)
                let order = permutation(keys, count: spec.vertexCount)
                let built = Built(spec, insertion: order)
                let unit = Double(sign: .plus, exponent: exponent, significand: 1)
                let large = Double(1 << 53) * unit
                let palette = [-large, -3 * unit, -unit, 0, unit, 3 * unit, large]
                let costs = arcs.map { palette[$0.weight + 3] }
                let ids = built.edgeIDs
                let weight = CostDefinition<AdjacencyList, Double> { edge, _ in costs[ids[edge]!] }
                let table = built.graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight))

                for a in spec.vertices {
                    for b in spec.vertices {
                        let source = built.vertices[a]
                        let target = built.vertices[b]
                        let routes = a == b ? [[]] : spec.looplessRoutes(from: a, to: b)
                        let minimum = routes.map { route in route.reduce(0.0) { $0 + costs[$1] } }.min()
                        let expected = minimum.map(Cost.finite) ?? .infinite
                        let context = "\(a)→\(b), order \(order), exponent \(exponent)"
                        #expect(table.distance(from: source, to: target) == expected, "\(context)")
                        let path = table.path(from: source, to: target, in: built.graph)
                        #expect((path != nil) == (minimum != nil), "\(context)")
                        guard let path else { continue }
                        if let problem = built.walkProblem(path, from: a, to: b) {
                            Issue.record("\(context): \(problem)")
                            continue
                        }
                        let actual = path.edges.reduce(0.0) { $0 + costs[built.id($1)] }
                        #expect(actual == minimum, "\(context)")
                    }
                }
            }
        }
    }
#endif
