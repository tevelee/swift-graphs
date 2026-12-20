#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Foundation
    import Graphs
    import PropertyBased
    import Testing

    @Suite(.replaySeed)
    struct RoundedRouteProperties {
        @Test func roundedRoutesMatchLooplessEnumeration() async {
            let extras = GraphGen.graph(edges: 0 ... 8, weights: 0 ... 5)
            await propertyCheck(count: iterations, input: extras, GraphGen.keys, Gen.int(in: -900 ... 900)) { extra, keys, exponent in
                // Each step rounds down to zero or up to four units when added to the prefix.
                // Grouping the four steps first reverses which route wins against the direct edge.
                let unit = Double(sign: .plus, exponent: exponent, significand: 1)
                let prefix = Double(1 << 53) * unit
                let down = exponent.isMultiple(of: 2)
                let palette = [0, unit, 3 * unit, prefix, prefix.nextUp, prefix + 14 * unit]
                let chain = (1 ... 4).map { Arc(source: $0, target: $0 + 1, weight: down ? 1 : 2) }
                let arcs =
                    [Arc(source: 0, target: 1, weight: 3)] + chain
                    + [Arc(source: 0, target: 5, weight: down ? 4 : 5)] + extra.arcs
                let spec = GraphSpec(vertexCount: max(6, extra.vertexCount), arcs: arcs)
                let costs = arcs.map { palette[$0.weight] }
                let built = Built(spec)
                let ids = built.edgeIDs
                let weight = CostDefinition<AdjacencyList, Double> { edge, _ in costs[ids[edge]!] }
                let rank = permutation(keys, count: spec.vertexCount)
                let vertices = built.vertexIDs
                let hierarchy = built.graph.contractionHierarchy(weight: .nonnegative(weight), vertexRank: { rank[vertices[$0]!] })
                let search = BidirectionalDijkstra(on: built.graph, edgeWeight: .nonnegative(weight))
                guard let data = try? JSONEncoder().encode(hierarchy.snapshot()),
                    let snapshot = try? JSONDecoder().decode(ContractionHierarchySnapshot<Built.Vertex, Double>.self, from: data)
                else {
                    Issue.record("Hierarchy snapshot failed to round-trip")
                    return
                }
                let restored = ContractionHierarchy.restore(from: snapshot, graph: built.graph, weight: .nonnegative(weight))

                for a in spec.vertices {
                    for b in spec.vertices {
                        let source = built.vertices[a]
                        let target = built.vertices[b]
                        let routes = a == b ? [[]] : spec.looplessRoutes(from: a, to: b)
                        let expected = routes.map { route in route.reduce(0.0) { $0 + costs[$1] } }.min()

                        func check(_ name: String, _ distance: Double?, _ path: Path<Built.Vertex, Built.Edge>?) {
                            let context = "\(name) \(a)→\(b), exponent \(exponent)"
                            #expect(distance == expected, "\(context)")
                            #expect((path != nil) == (expected != nil), "\(context)")
                            guard let path else { return }
                            if let problem = built.walkProblem(path, from: a, to: b) {
                                Issue.record("\(context): \(problem)")
                                return
                            }
                            let actual = path.edges.reduce(0.0) { $0 + costs[built.id($1)] }
                            #expect(actual == expected, "\(context)")
                        }

                        let result = search.shortestPath(from: source, to: target)
                        check("bidirectional", result.totalDistance.finiteValue, result.path)
                        for (name, index) in [("prepared", hierarchy), ("restored", restored)] {
                            check(name, index.shortestDistance(from: source, to: target), index.shortestPath(from: source, to: target))
                        }
                    }
                }
            }
        }
    }
#endif
