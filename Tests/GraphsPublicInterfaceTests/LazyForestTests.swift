#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing
    @Test func forestEdgeSequences() {
        let g = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (0, 2, 4)
            (1, 2, 2)
            (3, 4, 3)
        }.undirected()
        let edges = g.spanningTreeEdges(using: .prim(weight: .value))
        #expect(Array(edges) == g.minimumSpanningForest(using: .prim(weight: .value)).edges())
        #expect(Array(g.spanningTreeEdges(using: .prim(weight: .value, startVertex: 3))).count == 1)
        #expect(Array(g.spanningTreeEdges(using: .kruskal(weight: .value))) == g.minimumSpanningForest(using: .kruskal(weight: .value)).edges())
        #expect(Array(g.spanningTreeEdges(using: .boruvka(weight: .value))) == g.minimumSpanningForest(using: .boruvka(weight: .value)).edges())
    }

    @Test func edgeSelectionForwardsEventsInOrder() {
        let g = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (1, 2, 2)
            (2, 3, 3)
        }
        var events: [String] = []
        let prim = Prim<WeightedGraph<Int, Int>, Int>(weight: .value)
        let edges = g.spanningTreeEdges(
            using: prim.observing {
                if case .edgeAdded = $0 { events.append("strategy") }
            }
        ).observing { if case .edgeAdded = $0 { events.append("sequence") } }
        let it = edges.makeIterator()
        #expect(events.isEmpty)
        #expect(it.next() != nil)
        #expect(events == ["strategy", "sequence"])
        var accepted = 0
        let forest = g.spanningTreeEdges(using: .kruskal(weight: .value)).observing { if case .edgeAdded = $0 { accepted += 1 } }
        #expect(Array(forest.prefix(2)).count == 2)
        #expect(accepted == 2)
    }

    @Test func sortedEdgesCheckForCancellationBetweenRequests() async {
        let counts = await Task {
            let graph = WeightedGraph<Int, Int> {
                (0, 1, 1)
                (1, 2, 2)
                (2, 3, 3)
            }
            var accepted = 0
            #expect(throws: CancellationError.self) {
                try graph.withTaskCancellation { view in
                    let edges = view.spanningTreeEdges(using: .kruskal(weight: view.costFromBase(.value)))
                    for _ in edges {
                        accepted += 1
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                }
            }
            return (accepted, Array(graph.spanningTreeEdges(using: .kruskal(weight: .value))).count)
        }.value
        #expect(counts.0 == 1)
        #expect(counts.1 == 3)
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @Test func forestWithoutEdges() {
        for vertices in [[Int](), [0]] {
            let graph = InlineGraph(vertices: vertices) { _ in [Int]() }
            #expect(Array(graph.spanningTreeEdges(using: .prim(weight: .unit))).isEmpty)
            #expect(Array(graph.spanningTreeEdges(using: .kruskal(weight: .unit))).isEmpty)
            #expect(Array(graph.spanningTreeEdges(using: .boruvka(weight: .unit))).isEmpty)
        }
    }
#endif
