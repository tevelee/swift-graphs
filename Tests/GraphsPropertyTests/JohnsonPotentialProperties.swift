#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import PropertyBased
    import Testing

    @Suite(.replaySeed)
    struct JohnsonPotentialProperties {
        @Test func roundedPrefixPreservesEveryDownstreamCost() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, Gen.int(in: 53 ... 60)) { original, key, exponent in
                let entry = key % original.vertexCount
                let start = original.vertexCount
                let large = 1 << exponent
                // The three-edge prefix costs zero in travel order because adding one rounds down.
                // Its direct competitor costs one. Reweighting can make both look equally cheap.
                let prefix = [
                    Arc(source: start, target: start + 1, weight: large),
                    Arc(source: start + 1, target: start + 2, weight: 1),
                    Arc(source: start + 2, target: entry, weight: -large),
                    Arc(source: start, target: entry, weight: 1),
                ]
                let built = Built(GraphSpec(vertexCount: start + 3, arcs: original.arcs + prefix))
                let table = built.graph.shortestPathsForAllPairs(using: .johnson(weight: built.weight))
                let expected = original.distances(from: entry)
                let source = built.vertices[start]
                for b in original.vertices {
                    let target = built.vertices[b]
                    let context = "via \(entry) to \(b), exponent \(exponent)"
                    let minimum = expected[b].map(Double.init)
                    #expect(table.distance(from: source, to: target) == (minimum.map(Cost.finite) ?? .infinite), "\(context)")
                    let path = table.path(from: source, to: target, in: built.graph)
                    do {
                        try built.spec.validateShortestPath(path.map(built.route), from: start, to: b, optimum: minimum)
                    } catch {
                        Issue.record("\(context): \(error)")
                    }
                }
            }
        }
    }
#endif
