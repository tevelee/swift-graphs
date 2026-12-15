#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Graphs
    import Testing

    @Test func pruneSmallCliquesBeforeExploringBranches() {
        let g = InlineGraph(edges: [(0, 1), (1, 2), (2, 0), (2, 3), (3, 4), (5, 5)])
        let large = g.findCliques(using: .bronKerbosch().minimumSize(3).minimumSize(2))
        #expect(large.cliques.map { Set($0) } == [[0, 1, 2]])
        let paired = g.findCliques(using: .bronKerbosch().containing(2).containing(3))
        #expect(paired.cliques.map { Set($0) } == [[2, 3]])
        #expect(g.findCliques(using: .bronKerbosch().containing(1).containing(3)).cliques.isEmpty)
        #expect(g.findCliques(using: .bronKerbosch().containing(99)).cliques.isEmpty)
        #expect(g.findCliques(using: .bronKerbosch().containing(5)).cliques == [[5]])
        var visits = 0
        let impossible = g.findCliques(using: .bronKerbosch().minimumSize(7).observing { _ in visits += 1 })
        #expect(impossible.cliques.isEmpty && visits == 0)
    }

    @Test func constrainedCliquesMatchEveryFourVertexGraph() {
        let edges = [(0, 1), (0, 2), (0, 3), (1, 2), (1, 3), (2, 3)]
        for mask in 0 ..< 64 {
            let graph = InlineGraph(vertices: 0 ..< 4) { v in
                edges.enumerated().compactMap { i, edge in
                    edge.0 == v && mask & (1 << i) != 0 ? edge.1 : nil
                }
            }
            let all = graph.findCliques().cliques
            for vertex in 0 ..< 4 {
                let expected = all.filter { $0.count >= 2 && $0.contains(vertex) }.map { Set($0) }
                let stream = graph.maximalCliques(using: .bronKerbosch().containing(vertex).minimumSize(2))
                let actual = stream.map { Set($0) }
                #expect(actual.count == expected.count && Set(actual) == Set(expected))
                #expect(stream.map { Set($0) } == actual)
            }
        }
    }
    @Test func cliqueStreamForwardsBothObserversAndStopsAtFirstAnswer() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2)])
        var events: [String] = []
        let stream = graph.maximalCliques(
            using: .bronKerbosch().containing(0).observing { event in
                if case .cliqueFound = event { events.append("strategy") }
            }
        ).observing { event in
            if case .cliqueFound = event { events.append("sequence") }
        }
        #expect(events.isEmpty)
        #expect(Array(stream.prefix(1)).count == 1)
        #expect(events == ["strategy", "sequence"])
    }
#endif
