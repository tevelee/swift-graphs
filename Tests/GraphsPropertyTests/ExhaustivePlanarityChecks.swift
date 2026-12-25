#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import Graphs
    import Testing

    @Suite(.replaySeed)
    struct ExhaustivePlanarityChecks {
        @Test func embeddingsCertifyEverySimpleGraph() {
            let maximum = SmallGraphs.full ? 6 : 5
            var planar = 0
            var nonPlanar = 0
            for count in 0 ... maximum {
                let pairs = (0 ..< count).flatMap { u in (0 ..< u).map { (u, $0) } }
                let masks = 0 ..< (1 << pairs.count)
                for size in 0 ... pairs.count {
                    for mask in masks where mask.nonzeroBitCount == size {
                        // Include isolates and exercise the projection of loops and reciprocal arcs.
                        var arcs = (0 ..< count).map { Arc(source: $0, target: $0, weight: 1) }
                        for (bit, pair) in pairs.enumerated() where mask & (1 << bit) != 0 {
                            arcs.append(Arc(source: pair.0, target: pair.1, weight: 1))
                            arcs.append(Arc(source: pair.1, target: pair.0, weight: 1))
                        }
                        let spec = GraphSpec(vertexCount: count, arcs: arcs)
                        let built = Built(spec)
                        let result = built.graph.planarEmbedding(using: .leftRight())
                        let (isPlanar, problem) = built.checkCertificate(result)
                        if isPlanar { planar += 1 } else { nonPlanar += 1 }
                        if let problem {
                            Issue.record("n=\(count), mask=\(mask), \(spec.testDescription): \(built.describe(result)), \(problem)")
                            return
                        }
                    }
                }
            }
            #expect(planar == (SmallGraphs.full ? 33_170 : 1_099))
            #expect(nonPlanar == (SmallGraphs.full ? 698 : 1))
        }
    }
#endif
