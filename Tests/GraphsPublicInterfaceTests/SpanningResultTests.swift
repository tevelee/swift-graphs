#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct SpanningResultTests {
        @Test func onlyTheFinalSumMustFit() throws {
            let roads = WeightedGraph<Int, UInt8>(edges: [(0, 1, 200), (1, 2, 100)])
            let forest = roads.minimumSpanningForest(weight: .value)
            let tree = try #require(roads.minimumSpanningTree(weight: .value))
            #expect(forest.totalWeight == nil)
            #expect(tree.totalWeight == nil)
            #expect(forest.edgeCount == 2 && tree.edgeCount == 2)
            let maximum = WeightedGraph<Int, UInt8>(edges: [(0, 1, 200), (1, 2, 55)])
            #expect(maximum.minimumSpanningForest(weight: .value).totalWeight == .max)
            let signed = WeightedGraph<Int, Int8>(edges: [(0, 1, -100), (1, 2, -100), (2, 3, 100)])
            #expect(signed.minimumSpanningForest(weight: .value).totalWeight == -100)
            let empty = WeightedGraph<Int, UInt8>()
            #expect(empty.minimumSpanningForest(weight: .value).totalWeight == 0)
        }

        @Test(arguments: [
            [0x1p54, -0x1p54, 1],
            [-0x1p1023, -0x1p1023, 0x1p1023, 0x1p1023, 1],
            [0x1p1023, 0x1p1023, 1, -0x1p1023, -0x1p1023],
        ])
        func totalWeightIsIndependentOfSelectionOrder(weights: [Double]) throws {
            // Every link is required. The large weights cancel, leaving one.
            let links = weights.enumerated().map { ($0.offset, $0.offset + 1, $0.element) }
            let graph = WeightedGraph(edges: links).undirected()
            #expect(try #require(graph.minimumSpanningTree(weight: .value)).totalWeight == 1)
            for forest in [
                graph.minimumSpanningForest(using: .prim(weight: .value)),
                graph.minimumSpanningForest(using: .kruskal(weight: .value)),
                graph.minimumSpanningForest(using: .boruvka(weight: .value)),
            ] {
                #expect(forest.edgeCount == weights.count)
                #expect(forest.totalWeight == 1)
            }
        }

        @Test func forestRoundsAfterCombiningComponents() {
            let tiny = Double.leastNonzeroMagnitude
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, -0x1p54), (2, 3, tiny), (4, 5, 0x1p54)]).undirected()
            let forest = graph.minimumSpanningForest(weight: .value)
            #expect(forest.treeCount == 3)
            #expect(forest.totalWeight == tiny)
        }

        @Test func aSmallWeightBreaksAHalfwayTie() {
            let graph = WeightedGraph<Int, Float>(edges: [(0, 1, 1), (1, 2, 0x1p-24), (2, 3, .leastNonzeroMagnitude)])
            #expect(graph.minimumSpanningForest(weight: .value).totalWeight == Float(1).nextUp)
        }

        @Test func infiniteTotalsRemainWeights() {
            for weight in [Double.greatestFiniteMagnitude, .infinity] {
                let graph = WeightedGraph<Int, Double>(edges: [(0, 1, weight), (1, 2, weight)])
                #expect(graph.minimumSpanningForest(weight: .value).totalWeight == .infinity)
            }
        }

        private func componentCount<F: Forest & VertexListGraph & EdgeListGraph>(_ graph: F) -> Int { graph.treeCount }

        private func links<T: Tree & EdgeListGraph>(_ tree: T) -> Int { tree.edgeCount }

        @Test func aTreeIsImmediatelyNavigableFromEitherEnd() throws {
            let roads = WeightedGraph<String, Int> {
                ("B", "A", 3)
                ("B", "C", 2)
                ("A", "C", 9)
            }.undirected()
            let tree = try #require(roads.minimumSpanningTree(weight: .value))
            #expect(links(tree) == 2 && componentCount(tree) == 1)
            #expect(tree.totalWeight == 5)
            let trip = try #require(tree.path(from: "C", to: "A"))
            #expect(trip.vertices == ["C", "B", "A"])
            #expect(trip.edges.map { tree[$0] } == [2, 3])
            #expect(tree.path(from: "missing", to: "missing") == nil)
            #expect(tree.rooted(at: "C")?.parent(of: "B") == "C")
            #expect(tree.edge(from: "A", to: "C") == nil)
            #expect(tree.inDegree(of: "B") == 2)
        }

        @Test func aCustomStrategyCanReturnOnlyAnAcyclicSelection() throws {
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
            let edges = Array(graph.edges())
            let forest = try #require(MinimumSpanningForest(in: graph, vertices: 0 ... 2, edges: [edges[0]], totalWeight: 3))
            #expect(componentCount(forest) == 2 && forest.totalWeight == 3)
            #expect(MinimumSpanningForest(in: graph, vertices: 0 ... 2, edges: edges, totalWeight: 9) == nil)
            #expect(MinimumSpanningForest(in: graph, vertices: [0], edges: [edges[0]], totalWeight: 3) == nil)
            #expect(MinimumSpanningForest(in: graph, vertices: 0 ... 2, edges: [edges[0], edges[0]], totalWeight: 6) == nil)
        }

        private struct UnitTree: MinimumSpanningTreeAlgorithm {
            typealias Graph = InlineGraph<Int, SimpleEdge<Int>>

            func minimumSpanningTree(in graph: Graph, observation: AlgorithmObservation<Int>?) -> MinimumSpanningTree<Graph, Int>? {
                let edges = Array(graph.edges())
                observation?.receive(edges.count)
                return MinimumSpanningTree(in: graph, vertices: graph.vertices(), edges: edges, totalWeight: edges.count)
            }
        }

        @Test func aTreeOnlyStrategyCanValidateAndObserveItsSelection() throws {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            var counts: [Int] = []
            let strategy = UnitTree().observing { counts.append($0) }
            let tree = try #require(graph.minimumSpanningTree(using: strategy))
            #expect(tree.totalWeight == 2 && tree.treeCount == 1)
            #expect(counts == [2])
            #expect(UnitTree().minimumSpanningTree(in: InlineGraph(edges: [(0, 1), (2, 3)])) == nil)
            #expect(UnitTree().minimumSpanningTree(in: InlineGraph(edges: [(0, 1), (1, 0)])) == nil)
            #expect(UnitTree().minimumSpanningTree(in: InlineGraph(edges: [])) == nil)
        }

        @Test func specifyingAStartNarrowsPrimToASingleTree() throws {
            func supportsForests<A: MinimumSpanningTreeAlgorithm>(_ strategy: A) -> Bool {
                A.self is any MinimumSpanningForestAlgorithm.Type
            }
            let graph = WeightedGraph<Int, Int> {
                (0, 1, 5)
                (2, 3, 7)
            }
            let prim = Prim<WeightedGraph<Int, Int>, Int>(weight: .value)
            var accepted: [Int] = []
            let local = prim.startingAt(2).observing { event in
                if case .edgeAdded(_, let weight) = event { accepted.append(weight) }
            }
            #expect(!supportsForests(prim.startingAt(2)))
            #expect(!supportsForests(local))
            let tree = try #require(local.minimumSpanningTree(in: graph))
            #expect(Set(tree.vertices()) == [2, 3] && tree.totalWeight == 7)
            #expect(accepted == [7])
            #expect(Array(graph.spanningTreeEdges(using: local)) == tree.edges())
            #expect(accepted == [7, 7])
            #expect(graph.minimumSpanningTree(using: .prim(weight: .value).startingAt(9)) == nil)
            #expect(Array(graph.spanningTreeEdges(using: prim.startingAt(9))).isEmpty)
        }

        @Test func observedForestStrategiesSelectOncePerQuery() throws {
            let graph = WeightedGraph<Int, Int> {
                (0, 1, 5)
                (1, 2, 7)
            }
            var accepted = 0
            let prim = Prim<WeightedGraph<Int, Int>, Int>(weight: .value).observing {
                if case .edgeAdded = $0 { accepted += 1 }
            }
            let tree = try #require(graph.minimumSpanningTree(using: prim))
            #expect(accepted == 2)
            let forest = graph.minimumSpanningForest(using: prim)
            #expect(accepted == 4)
            #expect(tree.edges() == forest.edges())
        }

        @Test func everyStrategyKeepsIsolatesAndRejectsDisconnectedTrees() throws {
            let graph = WeightedGraph<Int, Int>(vertices: [0, 1, 2]) { (1, 0, 4) }.undirected()
            #expect(graph.minimumSpanningTree(weight: .value) == nil)
            #expect(graph.minimumSpanningTree(using: .prim(weight: .value)) == nil)
            #expect(graph.minimumSpanningTree(using: .boruvka(weight: .value)) == nil)
            for forest in [
                graph.minimumSpanningForest(weight: .value),
                graph.minimumSpanningForest(using: .prim(weight: .value)),
                graph.minimumSpanningForest(using: .boruvka(weight: .value)),
            ] {
                #expect(componentCount(forest) == 2)
                #expect(forest.totalWeight == 4 && forest.contains(vertex: 2))
                #expect(forest.outDegree(of: 2) == 0)
                #expect(forest.rootedForest()?.trees.map(\.vertexCount) == [2, 1])
                #expect(forest.path(from: 0, to: 2) == nil)
                #expect(forest.path(from: 0, to: 1)?.edges.map { forest[$0] } == [4])
            }
            let single = try #require(graph.minimumSpanningTree(using: .prim(weight: .value).startingAt(2)))
            #expect(links(single) == 0 && single.totalWeight == 0)
            #expect(single.path(from: 2, to: 2)?.vertices == [2])
        }
    }
#endif
