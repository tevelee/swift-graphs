#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct WeightedPageRankProperties {
        /// Compare every observed iterate with multiplication by a dense transition matrix.
        /// The nine bits select directed links, including loops. One link occurs twice.
        @Test func personalizedWalksOnAllThreeVertexLinkSets() throws {
            let restart = [0.75, 0.0, 0.25]
            let weights = DictionaryPropertyMap([0: 3.0, 2: 1.0], defaultValue: 0.0)
            let strengths = [0.0, 2, 1, 3, 1, 2, 1, 0, 4]
            for mask in 0 ..< 512 {
                var graph = InlineGraph<Int, SimpleEdge<Int>>()
                for vertex in 0 ..< 3 { _ = graph.addVertex(vertex) }
                var transition = Array(repeating: Array(repeating: 0.0, count: 3), count: 3)
                for bit in strengths.indices where mask & (1 << bit) != 0 {
                    let source = bit / 3
                    let target = bit % 3
                    let copies = bit == 1 ? 2 : 1
                    for _ in 0 ..< copies { _ = graph.addEdge(from: source, to: target) }
                    transition[source][target] = Double(copies) * strengths[bit]
                }
                for source in 0 ..< 3 {
                    let total = transition[source].reduce(0, +)
                    for target in 0 ..< 3 {
                        let linked = total == 0 ? restart[target] : transition[source][target] / total
                        transition[source][target] = 0.25 * restart[target] + 0.75 * linked
                    }
                }

                var snapshots: [[Int: Double]] = []
                let strategy = PageRankCentralityAlgorithm<InlineGraph<Int, SimpleEdge<Int>>>(dampingFactor: 0.75, maxIterations: 4, tolerance: 0)
                    .weighted(by: .edge { strengths[3 * $0.source + $0.destination] })
                    .personalized(by: weights)
                    .observing { event in
                        if case .iterationFinished(let snapshot) = event { snapshots.append(snapshot.values) }
                    }
                var output = DictionaryPropertyMap<Int, Double>(defaultValue: -1)
                let status = try graph.centrality(storingIn: &output, using: strategy)
                #expect(status.iterations == 4 && snapshots.count == 4, "link mask \(mask)")
                #expect((0 ..< 3).allSatisfy { snapshots.last?[$0] == output[$0] }, "link mask \(mask)")
                var expected = restart
                for (iteration, actual) in snapshots.enumerated() {
                    expected = (0 ..< 3).map { target in
                        (0 ..< 3).reduce(0.0) { $0 + expected[$1] * transition[$1][target] }
                    }
                    for vertex in 0 ..< 3 {
                        let score = try #require(actual[vertex])
                        #expect(abs(score - expected[vertex]) < 1e-12, "link mask \(mask), iteration \(iteration), vertex \(vertex)")
                    }
                }
            }
        }
    }
#endif
