#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    @testable import Graphs
    import Testing

    struct ColoringAlgorithmTests {

        @Test func welshPowellUsesExactlyTheAvailablePalette() {
            let graph = Fixture.complete.makeGraph()
            let result = graph.colorGraph(using: WelshPowellColoringAlgorithm<AdjacencyList, NamedColor>())
            #expect(result.isProper)
            #expect(Set(result.vertexColors.values) == Set(NamedColor.allCases))
        }

        @Test func oneWayEdgeRequiresDistinctEndpointColors() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            for coloring in [graph.colorGraph(using: .dsatur()), graph.colorGraph(using: .welshPowell())] {
                #expect(coloring.isProper)
                #expect(coloring.color(for: a) != coloring.color(for: b))
            }
        }

        /// Sequential coloring checked only successors, so the later-colored end of a one-way edge took the
        /// earlier end's color. Found by `sequentialColoringIsFirstFitAlongItsOrdering`.
        @Test func sequentialColoringSeparatesBothEndsOfAOneWayEdge() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            for coloring in [
                graph.colorGraph(using: .sequential(orderUsing: .reverseCuthillMcKee())),
                graph.colorGraph(using: .sequential(orderUsing: .smallestLastVertex())),
            ] {
                #expect(coloring.isProper)
                #expect(coloring.color(for: a) != coloring.color(for: b))
            }
        }

        /// Sequential coloring recognized only the two built-in orderings by type. Any other ordering, including
        /// a built-in one wrapped by `observing`, was ignored for the vertex-list order.
        /// Found by `sequentialColoringIsFirstFitAlongItsOrdering`.
        @Test func sequentialColoringFollowsAnyOrdering() {
            struct ReversedOrdering: VertexOrderingAlgorithm {
                enum Event {}
                func orderVertices(in graph: AdjacencyList, observation: AlgorithmObservation<Event>?) -> [AdjacencyList.VertexDescriptor] {
                    graph.vertices().reversed()
                }
            }
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)

            let reversed = graph.colorGraph(using: .sequential(orderUsing: ReversedOrdering()))
            let plain = graph.colorGraph(using: .sequential(orderUsing: .smallestLastVertex()))
            let observed = graph.colorGraph(using: .sequential(orderUsing: .smallestLastVertex().observing { _ in }))

            #expect(reversed.color(for: b) == 0)
            #expect(reversed.color(for: a) == 1)
            #expect([a, b].map(observed.color(for:)) == [a, b].map(plain.color(for:)))
        }

        /// `chromaticNumber` was documented as the minimum number of colors, but it is the count of the
        /// coloring at hand: greedy coloring of a path in an unlucky vertex order uses three colors.
        @Test func chromaticNumberCountsTheColorsOfThisColoring() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let d = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            for (x, y) in [(a, b), (b, c), (c, d)] {
                graph.addEdge(from: x, to: y)
                graph.addEdge(from: y, to: x)
            }

            let greedy = graph.colorGraph(using: .greedy())
            let dsatur = graph.colorGraph(using: .dsatur())

            #expect(greedy.isProper)
            #expect(greedy.chromaticNumber == greedy.colorCount)
            #expect(greedy.chromaticNumber == 3)
            #expect(dsatur.chromaticNumber == 2)
        }

        // MARK: - Coloring strategies

        enum Strategy: CaseIterable, Sendable {
            case greedy, dsatur, welshPowell, smallestLast, reverseCuthillMcKee

            func color(_ graph: AdjacencyList) -> GraphColoring<AdjacencyList.VertexDescriptor, Int> {
                switch self {
                    case .greedy: graph.colorGraph(using: .greedy())
                    case .dsatur: graph.colorGraph(using: .dsatur())
                    case .welshPowell: graph.colorGraph(using: .welshPowell())
                    case .smallestLast: graph.colorGraph(using: .sequential(orderUsing: .smallestLastVertex()))
                    case .reverseCuthillMcKee: graph.colorGraph(using: .sequential(orderUsing: .reverseCuthillMcKee()))
                }
            }
        }

        enum Fixture: CaseIterable, Sendable {
            case empty, isolated, edge, path, complete, bipartite, twoEdges, twoPaths, pentagon

            // Each pair represents both directions. Keep insertion order for tie breaking.
            var edges: [(Int, Int)] {
                switch self {
                    case .empty, .isolated: []
                    case .edge: [(0, 1)]
                    case .path: [(0, 1), (1, 2), (0, 3)]
                    case .complete: [(0, 1), (0, 2), (0, 3), (1, 2), (1, 3), (2, 3)]
                    case .bipartite: [(0, 2), (0, 3), (1, 2), (1, 3)]
                    case .twoEdges: [(0, 1), (2, 3)]
                    case .twoPaths: [(0, 1), (2, 3), (3, 4)]
                    case .pentagon: [(0, 1), (1, 2), (2, 3), (3, 4), (4, 0)]
                }
            }

            var vertexCount: Int {
                switch self {
                    case .empty: 0
                    case .isolated: 1
                    case .edge: 2
                    case .path, .complete, .bipartite, .twoEdges: 4
                    case .twoPaths, .pentagon: 5
                }
            }

            var colorCount: Int {
                switch self {
                    case .empty: 0
                    case .isolated: 1
                    case .complete: 4
                    case .pentagon: 3
                    default: 2
                }
            }

            func makeGraph() -> AdjacencyList {
                var graph = AdjacencyList()
                let vertices = ["A", "B", "C", "D", "E"].prefix(vertexCount).map { label in
                    graph.addVertex { $0.label = label }
                }
                for (u, v) in edges {
                    graph.addEdge(from: vertices[u], to: vertices[v])
                    graph.addEdge(from: vertices[v], to: vertices[u])
                }
                return graph
            }
        }

        @Test(arguments: Strategy.allCases, Fixture.allCases)
        func colorsEveryVertex(strategy: Strategy, fixture: Fixture) throws {
            let graph = fixture.makeGraph()
            let coloring = strategy.color(graph)
            #expect(coloring.isProper)
            #expect(coloring.chromaticNumber == fixture.colorCount)
            #expect(coloring.vertexColors.count == fixture.vertexCount)

            let colors = try graph.vertices().map { vertex in
                try #require(coloring.color(for: vertex))
            }
            try #require(colors.count == fixture.vertexCount)
            #expect(Set(colors).count == fixture.colorCount)
            for (u, v) in fixture.edges {
                #expect(colors[u] != colors[v], "Adjacent vertices at indices \(u) and \(v)")
            }

            switch (strategy, fixture) {
                case (.greedy, .twoEdges): #expect(colors == [0, 1, 0, 1])
                case (.smallestLast, _), (.reverseCuthillMcKee, _): break
                case (_, .path): #expect(colors == [0, 1, 0, 1])
                case (_, .complete): #expect(colors == [0, 1, 2, 3])
                case (_, .bipartite): #expect(colors == [0, 0, 1, 1])
                default: break
            }
        }

        // MARK: - Multi-Backend Coverage

        @Test func greedyColoringIsProper_allBackends() {
            func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
            where
                G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues,
                G.VertexDescriptor: Hashable
            {
                // Bipartite graph: a-b, a-c, b-d, c-d (diamond without a→d direct)
                let a = graph.addVertex { $0.label = "a" }
                let b = graph.addVertex { $0.label = "b" }
                let c = graph.addVertex { $0.label = "c" }
                let d = graph.addVertex { $0.label = "d" }
                graph.addEdge(from: a, to: b)
                graph.addEdge(from: b, to: a)
                graph.addEdge(from: a, to: c)
                graph.addEdge(from: c, to: a)
                graph.addEdge(from: b, to: d)
                graph.addEdge(from: d, to: b)
                graph.addEdge(from: c, to: d)
                graph.addEdge(from: d, to: c)

                let coloring = graph.colorGraph(using: .greedy())
                #expect(coloring.isProper, "[\(backend)] greedy coloring must be proper (no two adjacent vertices share a color)")
                #expect(coloring.chromaticNumber == 2, "[\(backend)] bipartite diamond needs exactly 2 colors")
                #expect(coloring.vertexColors.count == 4, "[\(backend)] all 4 vertices colored")
            }
            var g1 = AdjacencyList()
            check(&g1, "default")
            var g4 = AdjacencyMatrix()
            check(&g4, "Matrix")
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                var g2 = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges())
                check(&g2, "CSR")
                var g3 = StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges())
                check(&g3, "COO")
            #endif
        }

        @Test func allColoringAlgorithmsProduceProperColoring_allBackends() {
            func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
            where
                G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues,
                G.VertexDescriptor: Hashable
            {
                // Pentagon (5-cycle): chromatic number is 3
                let a = graph.addVertex { $0.label = "a" }
                let b = graph.addVertex { $0.label = "b" }
                let c = graph.addVertex { $0.label = "c" }
                let d = graph.addVertex { $0.label = "d" }
                let e = graph.addVertex { $0.label = "e" }
                graph.addEdge(from: a, to: b)
                graph.addEdge(from: b, to: a)
                graph.addEdge(from: b, to: c)
                graph.addEdge(from: c, to: b)
                graph.addEdge(from: c, to: d)
                graph.addEdge(from: d, to: c)
                graph.addEdge(from: d, to: e)
                graph.addEdge(from: e, to: d)
                graph.addEdge(from: e, to: a)
                graph.addEdge(from: a, to: e)

                let greedy = graph.colorGraph(using: .greedy())
                let dsatur = graph.colorGraph(using: .dsatur())
                let welshPowell = graph.colorGraph(using: .welshPowell())

                #expect(greedy.isProper, "[\(backend)] greedy coloring is proper on pentagon")
                #expect(dsatur.isProper, "[\(backend)] DSatur coloring is proper on pentagon")
                #expect(welshPowell.isProper, "[\(backend)] Welsh-Powell coloring is proper on pentagon")
                #expect(greedy.chromaticNumber == 3, "[\(backend)] greedy: pentagon needs 3 colors")
                #expect(dsatur.chromaticNumber == 3, "[\(backend)] DSatur: pentagon needs 3 colors")
                #expect(welshPowell.chromaticNumber == 3, "[\(backend)] Welsh-Powell: pentagon needs 3 colors")
            }
            var g1 = AdjacencyList()
            check(&g1, "default")
            var g4 = AdjacencyMatrix()
            check(&g4, "Matrix")
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                var g2 = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges())
                check(&g2, "CSR")
                var g3 = StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges())
                check(&g3, "COO")
            #endif
        }

        // MARK: - Observation Support

        /// `GreedyColoringAlgorithm` emits `vertexExamined` for each vertex processed and `colorAssigned`
        /// when a color is assigned. Two ordered observations must each receive identical event sequences.
        @Test func greedyComposedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            // Undirected path a−b−c
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)

            var examined1 = 0
            var examined2 = 0
            var assigned1 = 0
            var assigned2 = 0

            typealias Cases = GreedyColoringAlgorithm<AdjacencyList, Int>.EventCases
            let algorithm = GreedyColoringAlgorithm<AdjacencyList, Int>()
                .observing(Cases.vertexExamined) { _ in examined1 += 1 }
                .observing(Cases.colorAssigned) { _ in assigned1 += 1 }
                .observing(Cases.vertexExamined) { _ in examined2 += 1 }
                .observing(Cases.colorAssigned) { _ in assigned2 += 1 }
            _ = algorithm.color(graph: graph, observation: nil)

            // Greedy examines each vertex once and assigns a color to each

            #expect(examined1 == 3, "greedy must examine all 3 vertices")
            #expect(examined2 == 3)
            #expect(assigned1 == 3, "greedy must assign a color to each vertex")
            #expect(assigned2 == 3)
            #expect(examined1 == examined2, "both observations must receive identical vertexExamined events")
            #expect(assigned1 == assigned2, "both observations must receive identical colorAssigned events")
        }

        /// Exercises all four DSatur events through an ordered observation chain.
        ///
        /// Graph: undirected triangle A−B−C (3 colors needed = 2 for triangle).
        /// - `examineVertex` fires when DSatur selects the next vertex to color.
        /// - `examineEdge` fires for each edge checked when finding available colors.
        /// - `assignColor` fires once per vertex when its color is decided.
        /// - `skipVertex` fires when a vertex is skipped (not triggered for triangle; just verify both see same count).
        /// Both observation groups must see identical event counts.
        @Test func dsaturComposedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: a, to: c)
            graph.addEdge(from: c, to: a)

            var examined1 = 0
            var examined2 = 0
            var examEdge1 = 0
            var examEdge2 = 0
            var assigned1 = 0
            var assigned2 = 0
            var skipped1 = 0
            var skipped2 = 0

            typealias Cases = DSaturColoringAlgorithm<AdjacencyList, Int>.EventCases
            let algorithm = DSaturColoringAlgorithm<AdjacencyList, Int>()
                .observing(Cases.vertexExamined) { _ in examined1 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge1 += 1 }
                .observing(Cases.colorAssigned) { _ in assigned1 += 1 }
                .observing(Cases.vertexSkipped) { _ in skipped1 += 1 }
                .observing(Cases.vertexExamined) { _ in examined2 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge2 += 1 }
                .observing(Cases.colorAssigned) { _ in assigned2 += 1 }
                .observing(Cases.vertexSkipped) { _ in skipped2 += 1 }
            _ = algorithm.color(graph: graph, observation: nil)

            // DSatur assigns a color to every vertex
            #expect(assigned1 == 3, "DSatur must assign a color to each of the 3 vertices")
            #expect(assigned2 == 3)
            // examineVertex fires at least once per vertex
            #expect(examined1 >= 3, "examineVertex fires when selecting next vertex to color")
            #expect(examined2 >= 3)
            // examineEdge fires when checking neighbors for color conflicts
            #expect(examEdge1 >= 1, "examineEdge fires for each edge checked during coloring")
            #expect(examEdge2 >= 1)
            // Both ordered observation groups must see identical event counts.
            #expect(examined1 == examined2)
            #expect(examEdge1 == examEdge2)
            #expect(assigned1 == assigned2)
            #expect(skipped1 == skipped2)
        }

        /// Exercises all four Welsh-Powell events through an ordered observation chain.
        ///
        /// Graph: undirected path A−B−C (A and C can share a color; B needs its own).
        /// - `examineVertex` fires during degree sorting and during coloring passes.
        /// - `examineEdge` fires when checking neighbor colors.
        /// - `assignColor` fires once per vertex when its color is decided (3 total).
        /// - `skipVertex` fires for already-colored vertices during the pass.
        /// Both observation groups must see identical event counts.
        @Test func welshPowellComposedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)

            var examined1 = 0
            var examined2 = 0
            var examEdge1 = 0
            var examEdge2 = 0
            var assigned1 = 0
            var assigned2 = 0
            var skipped1 = 0
            var skipped2 = 0

            typealias Cases = WelshPowellColoringAlgorithm<AdjacencyList, Int>.EventCases
            let algorithm = WelshPowellColoringAlgorithm<AdjacencyList, Int>()
                .observing(Cases.vertexExamined) { _ in examined1 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge1 += 1 }
                .observing(Cases.colorAssigned) { _ in assigned1 += 1 }
                .observing(Cases.vertexSkipped) { _ in skipped1 += 1 }
                .observing(Cases.vertexExamined) { _ in examined2 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge2 += 1 }
                .observing(Cases.colorAssigned) { _ in assigned2 += 1 }
                .observing(Cases.vertexSkipped) { _ in skipped2 += 1 }
            _ = algorithm.color(graph: graph, observation: nil)

            // Welsh-Powell assigns a color to every vertex
            #expect(assigned1 == 3, "Welsh-Powell must assign a color to each of the 3 vertices")
            #expect(assigned2 == 3)
            // examineVertex fires during sorting and during coloring passes
            #expect(examined1 >= 3, "examineVertex fires for each vertex considered")
            #expect(examined2 >= 3)
            // skipVertex fires for already-colored vertices encountered in a pass
            #expect(skipped1 >= 1, "skipVertex fires for already-colored vertices")
            #expect(skipped2 >= 1)
            // Both ordered observation groups must see identical event counts.
            #expect(examined1 == examined2)
            #expect(examEdge1 == examEdge2)
            #expect(assigned1 == assigned2)
            #expect(skipped1 == skipped2)
        }

        /// Exercises all five sequential-coloring events through an ordered observation chain.
        ///
        /// Graph: undirected path A−B−C (bidirectional edges) using SmallestLast ordering.
        /// - `useOrdering` fires once when the ordering algorithm is selected.
        /// - `examineVertex` fires for each vertex processed in the ordering.
        /// - `examineEdge` fires for each edge checked when finding available colors.
        /// - `assignColor` fires once per vertex when its color is decided.
        /// - `skipVertex` would fire for already-colored vertices (not triggered here; verify parity).
        /// Both observation groups must see identical event counts.
        @Test func sequentialComposedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)

            var useOrdering1 = 0
            var useOrdering2 = 0
            var examined1 = 0
            var examined2 = 0
            var examEdge1 = 0
            var examEdge2 = 0
            var assigned1 = 0
            var assigned2 = 0
            var skipped1 = 0
            var skipped2 = 0

            typealias Cases = SequentialVertexColoringAlgorithm<AdjacencyList, Int>.EventCases
            let algorithm = SequentialVertexColoringAlgorithm<AdjacencyList, Int>(
                using: SmallestLastVertexOrderingAlgorithm<AdjacencyList>()
            )
            .observing(Cases.orderingSelected) { useOrdering1 += 1 }
            .observing(Cases.vertexExamined) { _ in examined1 += 1 }
            .observing(Cases.edgeExamined) { _ in examEdge1 += 1 }
            .observing(Cases.colorAssigned) { _ in assigned1 += 1 }
            .observing(Cases.vertexSkipped) { _ in skipped1 += 1 }
            .observing(Cases.orderingSelected) { useOrdering2 += 1 }
            .observing(Cases.vertexExamined) { _ in examined2 += 1 }
            .observing(Cases.edgeExamined) { _ in examEdge2 += 1 }
            .observing(Cases.colorAssigned) { _ in assigned2 += 1 }
            .observing(Cases.vertexSkipped) { _ in skipped2 += 1 }
            _ = algorithm.color(graph: graph, observation: nil)

            // useOrdering fires once when the ordering algorithm is selected
            #expect(useOrdering1 == 1, "useOrdering fires exactly once")
            #expect(useOrdering2 == 1)
            // Sequential assigns a color to every vertex
            #expect(assigned1 == 3, "assignColor fires once per vertex (3 vertices)")
            #expect(assigned2 == 3)
            // examineVertex fires for each vertex in the ordering
            #expect(examined1 >= 3, "examineVertex fires for each vertex processed")
            #expect(examined2 >= 3)
            // examineEdge fires when checking neighbor colors
            #expect(examEdge1 >= 1, "examineEdge fires for each edge checked")
            #expect(examEdge2 >= 1)
            // Both ordered observation groups must see identical event counts.
            #expect(useOrdering1 == useOrdering2)
            #expect(examined1 == examined2)
            #expect(examEdge1 == examEdge2)
            #expect(assigned1 == assigned2)
            #expect(skipped1 == skipped2)
        }

        // MARK: - GraphColoring API and IntegerBasedColor

        /// `GraphColoring.vertices(with:)` returns all vertices assigned a given color.
        @Test func graphColoringVerticesWith() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            // Undirected path a−b−c: greedy assigns 0→a, 1→b, 0→c
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)

            let coloring = graph.colorGraph(using: .greedy())

            // vertices(with:) exercises the `compactMap` over vertexColors
            let color0Vertices = coloring.vertices(with: 0)
            let color1Vertices = coloring.vertices(with: 1)
            #expect(color0Vertices.count == 2, "a and c both get color 0 (non-adjacent)")
            #expect(color1Vertices.count == 1, "b gets color 1")
            #expect(coloring.chromaticNumber == 2, "path a−b−c needs exactly 2 colors")
        }

        /// `colorGraph()` no-arg convenience uses Greedy as the default.
        /// `Int.init(integerValue:)` and `Int.integerValue` are exercised by any `Int`-colored
        /// graph since `Int: IntegerBasedColor` via those conformances.
        @Test func colorGraphNoArgConvenienceAndIntColorInit() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)

            // no-arg colorGraph() covers the default-implementation method
            let coloring = graph.colorGraph()
            #expect(coloring.chromaticNumber >= 1)

            // Int.init(integerValue:) and Int.integerValue cover the IntegerBasedColor conformance
            let color = Int(integerValue: 42)
            #expect(color.integerValue == 42, "Int.integerValue returns self")
            #expect(Int(integerValue: 0).integerValue == 0)
        }
    }
#endif
