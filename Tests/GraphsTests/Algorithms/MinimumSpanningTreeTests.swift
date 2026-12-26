#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @testable import Graphs
    import Testing

    struct MinimumSpanningTreeTests {

        private final class IndexedChain: BidirectionalGraph, VertexListGraph, StoredIncidences {
            var outgoing: [Int] = []
            var incoming: [Int] = []
            var vertexCount: Int { 4 }
            func vertices() -> Range<Int> { 0 ..< 4 }
            func outgoingEdges(of vertex: Int) -> [Int] {
                outgoing.append(vertex)
                return vertex == 0 ? [] : [vertex - 1]
            }
            func incomingEdges(of vertex: Int) -> [Int] {
                incoming.append(vertex)
                return vertex == 3 ? [] : [vertex]
            }
            func source(of edge: Int) -> Int? { edge + 1 }
            func destination(of edge: Int) -> Int? { edge }
        }

        @Test func primReadsStoredRowsOnlyWhenExpandingTheirVertex() {
            let graph = IndexedChain()
            let edges = graph.spanningTreeEdges(using: .prim(weight: .uniform(1))).makeIterator()
            #expect(edges.next() == 0)
            #expect(graph.outgoing == [0])
            #expect(graph.incoming == [0])
            #expect(edges.next() == 1)
            #expect(graph.outgoing == [0, 1])
            #expect(graph.incoming == [0, 1])
        }

        enum Fixture: CaseIterable, Sendable {
            case singleton, pair, chain, square, sixCycle, parallel, signed

            var input: (count: Int, links: [(Int, Int, Double)], expected: [Double]) {
                switch self {
                    case .singleton: (1, [], [])
                    case .pair: (2, [(0, 1, 5)], [5])
                    case .chain: (4, [(0, 1, 1), (1, 2, 2), (2, 3, 1)], [1, 1, 2])
                    case .square: (4, [(0, 1, 1), (1, 2, 2), (2, 3, 3), (0, 3, 9)], [1, 2, 3])
                    case .sixCycle:
                        (6, [(0, 1, 1), (1, 2, 2), (0, 3, 3), (2, 5, 4), (3, 4, 5), (4, 5, 6)], [1, 2, 3, 4, 5])
                    case .parallel: (3, [(0, 1, 5), (0, 1, 1), (1, 2, 2)], [1, 2])
                    case .signed: (4, [(0, 1, -2), (0, 2, 0), (1, 2, -2), (2, 3, 0), (1, 3, 1)], [-2, -2, 0])
                }
            }

            func populate<G: TestablePropertyGraph>(_ graph: inout G)
            where G.EdgeProperties == EdgePropertyValues {
                let (count, links, _) = input
                let vertices = (0 ..< count).map { _ in graph.addVertex() }
                for (u, v, weight) in links {
                    graph.addEdge(from: vertices[u], to: vertices[v]) { $0.weight = weight }
                    graph.addEdge(from: vertices[v], to: vertices[u]) { $0.weight = weight }
                }
            }
        }

        private func createTestGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            Fixture.sixCycle.populate(&graph)
            return graph
        }

        @Test(arguments: Fixture.allCases)
        func minimumTreesAcrossBackends(_ fixture: Fixture) throws {
            let (count, _, expected) = fixture.input
            let total = expected.reduce(0, +)

            func check<G: TestablePropertyGraph & EdgeListGraph>(_ graph: inout G, _ backend: String) throws
            where G.EdgeProperties == EdgePropertyValues, G.VertexDescriptor: Hashable, G.EdgeDescriptor: Equatable {
                fixture.populate(&graph)
                let vertices = Set(graph.vertices())
                let cost = CostDefinition<G, Double>.property(\.weight)

                func verify(_ candidate: MinimumSpanningTree<G, Double>?, _ strategy: String) throws {
                    let context = "\(backend), \(strategy)"
                    let tree = try #require(candidate, "\(context)")
                    #expect(Set(tree.vertices()) == vertices, "\(context)")
                    #expect(tree.vertexCount == count, "\(context)")
                    #expect(tree.edgeCount == expected.count, "\(context)")
                    #expect(tree.totalWeight == total, "\(context)")
                    let weights = tree.edges().map { graph[$0].weight }.sorted()
                    #expect(weights == expected, "\(context)")
                }

                try verify(graph.minimumSpanningTree(using: .kruskal(weight: cost)), "Kruskal")
                try verify(graph.minimumSpanningTree(using: .boruvka(weight: cost)), "Borůvka")
                try verify(graph.minimumSpanningTree(using: .prim(weight: cost)), "Prim")
                for root in graph.vertices() {
                    try verify(graph.minimumSpanningTree(using: .prim(weight: cost, startVertex: root)), "Prim from \(root)")
                }
            }

            var list = AdjacencyList()
            try check(&list, "list")
            // A matrix stores one edge per ordered pair.
            if fixture != .parallel {
                var matrix = AdjacencyMatrix()
                try check(&matrix, "matrix")
            }
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                var csr = AdjacencyList.CSR.Indexed()
                try check(&csr, "CSR")
                var coo = AdjacencyList.COO.Indexed()
                try check(&coo, "COO")
            #endif
        }

        @Test func disconnectedPairsHaveNoSingleTree() {
            var graph = AdjacencyList()
            let v = (0 ..< 4).map { _ in graph.addVertex() }
            for (a, b, weight) in [(0, 1, 1.0), (2, 3, 2.0)] {
                graph.addEdge(from: v[a], to: v[b]) { $0.weight = weight }
                graph.addEdge(from: v[b], to: v[a]) { $0.weight = weight }
            }
            let cost = CostDefinition<AdjacencyList, Double>.property(\.weight)
            #expect(graph.minimumSpanningTree(using: .kruskal(weight: cost)) == nil)
            #expect(graph.minimumSpanningTree(using: .boruvka(weight: cost)) == nil)
            #expect(graph.minimumSpanningTree(using: .prim(weight: cost)) == nil)
            for forest in [
                graph.minimumSpanningForest(using: .kruskal(weight: cost)),
                graph.minimumSpanningForest(using: .boruvka(weight: cost)),
                graph.minimumSpanningForest(using: .prim(weight: cost)),
            ] {
                #expect(forest.edgeCount == 2)
                #expect(forest.vertexCount == 4)
                #expect(forest.totalWeight == 3)
                #expect(forest.treeCount == 2)
            }
        }

        @Test func kruskalPreservesSelectionWhenObservationIncludesTrailingCycles() {
            let graph = createTestGraph()
            typealias Algorithm = Kruskal<AdjacencyList, Double>
            typealias Cases = MinimumSpanningTreeEventCases<Algorithm.Vertex, Algorithm.Edge, Double>
            let strategy = Algorithm(weight: .property(\.weight))
            var examined = 0
            let observed = strategy.observing(Cases.edgeExamined) { _ in examined += 1 }
            let expected = graph.minimumSpanningForest(using: observed)
            let actual = graph.minimumSpanningForest(using: strategy)
            #expect(examined == graph.edgeCount)
            #expect(Array(actual.edges()) == Array(expected.edges()))
            #expect(actual.totalWeight == expected.totalWeight)
        }

        @Test func graphWideForestsCoverEveryVertexAndAnExplicitRootSelectsItsComponent() throws {
            var graph = AdjacencyList()
            let isolated = graph.addVertex()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            let d = graph.addVertex()
            // Single stored edges facing the roots exercise both orientations through the view.
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: d, to: c)
            let view = graph.undirected()
            let prim = view.minimumSpanningForest(using: .prim(weight: .uniform(1)))
            let kruskal = view.minimumSpanningForest(using: .kruskal(weight: .uniform(1)))
            let boruvka = view.minimumSpanningForest(using: .boruvka(weight: .uniform(1)))

            for forest in [prim, kruskal, boruvka] {
                #expect(Set(forest.vertices()) == Set([isolated, a, b, c, d]))
                #expect(forest.totalWeight == 2)
                #expect(forest.edgeCount == 2)
                let endpoints = forest.edges().map { Set([view.source(of: $0), view.destination(of: $0)].compactMap { $0 }) }
                #expect(Set(endpoints) == Set([Set([a, b]), Set([c, d])]))
            }
            let rooted = try #require(view.minimumSpanningTree(using: .prim(weight: .uniform(1), startVertex: c)))
            #expect(Set(rooted.vertices()) == Set([c, d]))
            #expect(rooted.edgeCount == 1)
            let singleton = try #require(view.minimumSpanningTree(using: .prim(weight: .uniform(1), startVertex: isolated)))
            #expect(Set(singleton.vertices()) == Set([isolated]))
            #expect(singleton.edgeCount == 0)
        }

        @Test func edgeListStrategiesEvaluateEachWeightOnce() throws {
            let graph = createTestGraph()
            var reads = 0
            let weight = CostDefinition<AdjacencyList, Double> { edge, graph in
                reads += 1
                return graph[edge].weight
            }
            let kruskal = try #require(graph.minimumSpanningTree(using: .kruskal(weight: weight)))
            #expect(reads == graph.edgeCount)
            reads = 0
            let boruvka = try #require(graph.minimumSpanningTree(using: .boruvka(weight: weight)))
            #expect(reads == graph.edgeCount)
            #expect(boruvka.totalWeight == kruskal.totalWeight)
        }

        @Test func emptyGraphHasNoMST() {
            let graph = AdjacencyList()
            #expect(graph.minimumSpanningTree(weight: .property(\.weight)) == nil)
            let mst = graph.minimumSpanningForest(using: .kruskal(weight: .property(\.weight)))
            #expect(mst.edgeCount == 0)
            #expect(mst.vertexCount == 0)
            #expect(mst.totalWeight == 0.0)
        }

        // MARK: - Observation Support

        private typealias Vertex = AdjacencyList.VertexDescriptor
        private typealias Edge = AdjacencyList.EdgeDescriptor
        private typealias Cases = MinimumSpanningTreeEventCases<Vertex, Edge, Double>

        private enum Strategy { case kruskal, prim, boruvka }

        private enum Step: Equatable {
            case visit(Vertex)
            case examine(Edge)
            case add(Edge, Double)
            case skip(Edge, String)
            case join(Vertex, Vertex)
            case finish(Int)
        }

        @Test func composedObserversReceiveTheSameStepsInOrder() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            for (u, v, weight) in [(a, b, 1.0), (b, c, 2.0)] {
                graph.addEdge(from: u, to: v) { $0.weight = weight }
                graph.addEdge(from: v, to: u) { $0.weight = weight }
            }

            func check<A: MinimumSpanningTreeAlgorithm<AdjacencyList, Double>>(_ strategy: A, _ name: Strategy) throws
            where A.Event == MinimumSpanningTreeEvent<Vertex, Edge, Double> {
                var first: [Step] = []
                var second: [Step] = []
                let observed =
                    strategy
                    .observing(Cases.vertexExamined) { first.append(.visit($0)) }
                    .observing(Cases.edgeExamined) { first.append(.examine($0)) }
                    .observing(Cases.edgeAdded) { first.append(.add($0.edge, $0.weight)) }
                    .observing(Cases.edgeSkipped) { first.append(.skip($0.edge, $0.reason)) }
                    .observing(Cases.verticesJoined) { first.append(.join($0.0, $0.1)) }
                    .observing(Cases.componentMergeFinished) { first.append(.finish($0)) }
                    .observing(Cases.vertexExamined) { second.append(.visit($0)) }
                    .observing(Cases.edgeExamined) { second.append(.examine($0)) }
                    .observing(Cases.edgeAdded) { second.append(.add($0.edge, $0.weight)) }
                    .observing(Cases.edgeSkipped) { second.append(.skip($0.edge, $0.reason)) }
                    .observing(Cases.verticesJoined) { second.append(.join($0.0, $0.1)) }
                    .observing(Cases.componentMergeFinished) { second.append(.finish($0)) }

                let tree = try #require(graph.minimumSpanningTree(using: observed), "\(name)")
                #expect(first == second, "\(name)")
                var examined: [Edge] = []
                var added: [Edge] = []
                var visited: [Vertex] = []
                var joins = 0
                var rounds = 0
                for step in first {
                    switch step {
                        case .visit(let vertex): visited.append(vertex)
                        case .examine(let edge): examined.append(edge)
                        case .add(let edge, let weight):
                            added.append(edge)
                            #expect(graph[edge].weight == weight, "\(name)")
                        case .skip: break
                        case .join: joins += 1
                        case .finish: rounds += 1
                    }
                }
                #expect(added.count == 2, "\(name)")
                #expect(added == tree.edges(), "\(name)")
                if name == .prim {
                    #expect(visited == [a, b, c])
                    #expect(!examined.isEmpty)
                } else {
                    #expect(examined.count == 4, "\(name)")
                    #expect(Set(examined) == Set(graph.edges()), "\(name)")
                    #expect(joins == 2, "\(name)")
                }
                if name == .boruvka { #expect(rounds > 0) }
            }

            let cost = CostDefinition<AdjacencyList, Double>.property(\.weight)
            try check(Kruskal(weight: cost), .kruskal)
            try check(Prim(weight: cost), .prim)
            try check(Boruvka(weight: cost), .boruvka)
        }

        /// Both ends of the lightest link choose it. That does not make it a skipped link.
        @Test func boruvkaReportsEachLinkOnce() {
            let graph = WeightedGraph(edges: [("A", "B", 1), ("B", "C", 2), ("A", "C", 3), ("C", "C", 0)]).undirected()
            var added: [Int] = []
            var skipped: [Int] = []
            let forest = graph.minimumSpanningForest(
                using: .boruvka(weight: .value).observing { event in
                    switch event {
                        case .edgeAdded(_, let weight): added.append(weight)
                        case .edgeSkipped(let edge, _): skipped.append(graph[edge])
                        default: break
                    }
                }
            )
            #expect(forest.totalWeight == 3)
            #expect(added == [1, 2])
            #expect(skipped.sorted() == [0, 3])
        }

        private func forests(of links: [(Int, Int, Int8)]) -> [MinimumSpanningForest<UndirectedGraphView<WeightedGraph<Int, Int8>>, Int8>] {
            let graph = WeightedGraph(edges: links).undirected()
            return [
                graph.minimumSpanningForest(using: .kruskal(weight: .value)),
                graph.minimumSpanningForest(using: .prim(weight: .value)),
                graph.minimumSpanningForest(using: .boruvka(weight: .value)),
            ]
        }

        /// The total is -100, but the two lightest links alone weigh -200.
        @Test func partialSumsCanLeaveTheWeightType() throws {
            for forest in forests(of: [(0, 1, -100), (1, 2, -100), (2, 3, 100)]) {
                #expect(forest.totalWeight == -100)
                #expect(try #require(MinimumSpanningTree(forest)).totalWeight == -100)
            }
        }

        /// Two components weigh 200 together. No tree spans them, so their sum does not matter.
        @Test func disconnectedGraphsWithLargeWeightsHaveNoTree() {
            for forest in forests(of: [(0, 1, 100), (2, 3, 100)]) {
                #expect(forest.edgeCount == 2)
                #expect(forest.treeCount == 2)
                #expect(MinimumSpanningTree(forest) == nil)
            }
            let graph = WeightedGraph<Int, Int8>(edges: [(0, 1, 100), (2, 3, 100)]).undirected()
            #expect(graph.minimumSpanningTree(using: .kruskal(weight: .value)) == nil)
            #expect(graph.minimumSpanningTree(using: .prim(weight: .value)) == nil)
            #expect(graph.minimumSpanningTree(using: .boruvka(weight: .value)) == nil)
        }
    }
#endif
