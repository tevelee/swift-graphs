import CompletionTesting
import Graphs
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct TraitCompletionTests {
    @Test func cliqueQueries() throws {
        let client = """
            typealias Network = InlineGraph<Int, SimpleEdge<Int>>
            func run(_ graph: Network, using strategy: some MaximalCliqueSequenceAlgorithm<Network>)
            """
        let direct = try completions(in: "\(client) { _ = strategy.1️⃣ }").map(\.name)
        #expect(direct.contains("maximalCliques(in:)"))
        #expect(direct.contains("cliques(in:)"))

        let graph = try completions(in: "\(client) { _ = graph.1️⃣ }").map(\.name)
        let lazyQueries = try completions(in: "\(client) { _ = graph.lazy.1️⃣ }").filter { $0.baseName == "cliques" }.map(\.name)
        let queries = Set(graph).intersection(["cliques()", "cliques(using:)", "maximalCliques()", "maximalCliques(using:)"])
        let choices = try completions(in: "\(client) { _ = graph.lazy.cliques(using: .1️⃣) }")
        let factories = choices.filter(\.isStaticMethod).map(\.name)
        #if CLIQUES_COMPLETIONS
            #expect(lazyQueries.sorted() == ["cliques()", "cliques(using:)"])
            #expect(queries == ["cliques()", "cliques(using:)"])
            #expect(factories == ["bronKerbosch()"])
        #else
            #expect(lazyQueries.isEmpty)
            #expect(queries.isEmpty)
            #expect(factories.isEmpty)
        #endif
    }

    @Test func tourStrategies() throws {
        for operation in ["Path", "Cycle"] {
            for family in ["eulerian", "hamiltonian"] {
                let client = "func use<G: BidirectionalGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable"
                let menu = try completions(in: "\(client) { _ = graph.\(family)\(operation)(using: .1️⃣) }")
                let strategies = Set(menu.filter(\.isStaticMethod).map(\.baseName))
                #if TOURS_COMPLETIONS
                    #expect(strategies == (family == "eulerian" ? ["hierholzer"] : ["backtracking", "heuristic"]))
                #else
                    #expect(strategies.isEmpty)
                #endif
            }
        }
    }

    @Test func strongComponentStrategiesOnOutgoingGraphs() throws {
        let declaration = "func use<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable"
        for operation in ["stronglyConnectedComponents", "condensation"] {
            let menu = try completions(in: "\(declaration) { _ = graph.\(operation)(using: .1️⃣) }")
            let strategies = Set(menu.filter(\.isStaticMethod).map(\.name))
            #if CORE_COMPLETIONS
                #expect(strategies.isEmpty)
            #else
                #expect(strategies == ["kosaraju()", "tarjan()"])
            #endif
        }
        #if !CORE_COMPLETIONS
            func use<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
                _ = graph.stronglyConnectedComponents(using: .kosaraju())
                _ = graph.stronglyConnectedComponents(using: .tarjan())
                _ = graph.condensation(using: .kosaraju())
                _ = graph.condensation(using: .tarjan())
            }
            use(InlineGraph(edges: [(0, 1), (1, 0)]))
        #endif
    }

    @Test func customStrategiesInCore() throws {
        let client = "func use(_ graph: WeightedGraph<Int, UInt>)"
        let members = Set(try completions(in: "\(client) { _ = graph.1️⃣ }").map(\.name))
        let hooks: Set<String> = ["allPaths(from:to:using:)", "kShortestPaths(from:to:k:using:)", "topologicalSort(using:)"]
        #expect(hooks.isSubset(of: members))
        let defaults: Set<String> = ["allPaths(from:to:maxLength:)", "kShortestPaths(from:to:k:weight:)", "topologicalSort()"]

        func strategies(_ call: String) throws -> Set<String> {
            let menu = try completions(in: "\(client) { _ = graph.\(call) }")
            return Set(menu.filter(\.isStaticMethod).map(\.baseName))
        }
        let paths = try strategies("allPaths(from: 0, to: 1, using: .1️⃣)")
        let shortest = try strategies("kShortestPaths(from: 0, to: 1, k: 2, using: .1️⃣)")
        let orders = try strategies("topologicalSort(using: .1️⃣)")
        #if CORE_COMPLETIONS
            #expect(members.isDisjoint(with: defaults))
            #expect(paths.isEmpty)
            #expect(shortest.isEmpty)
            #expect(orders.isEmpty)
        #else
            #expect(defaults.isSubset(of: members))
            #expect(paths == ["dfs", "yen"])
            #expect(shortest == ["yen"])
            #expect(orders == ["dfs", "kahn"])

            let graph = WeightedGraph<Int, UInt> { (0, 1, 1) }
            _ = graph.allPaths(from: 0, to: 1, using: .dfs())
            _ = graph.allPaths(from: 0, to: 1, using: .yen())
            _ = graph.kShortestPaths(from: 0, to: 1, k: 2, using: .yen())
            _ = graph.topologicalSort(using: .dfs())
            _ = graph.topologicalSort(using: .kahn())
        #endif
    }

    @Test func lazyGenerationsRequireConnectivity() throws {
        let menu = try completions(in: "func test(_ graph: WeightedGraph<Int, UInt>) { _ = graph.lazy.1️⃣ }")
        let batches = menu.filter { $0.baseName == "topologicalGenerations" }.map(\.name)
        #if CORE_COMPLETIONS
            #expect(batches.isEmpty)
        #else
            #expect(batches == ["topologicalGenerations()"])
        #endif
    }

    @Test func allPairsOperations() throws {
        let menu = try completions(in: "func test(_ graph: WeightedGraph<Int, UInt>) { _ = graph.1️⃣ }")
        let operations = ["shortestPathsForAllPairs", "shortestDistanceRows", "shortestPathRows"]
        let names = Set(menu.filter { $0.module == "Graphs" && operations.contains($0.baseName) }.map(\.name))
        var expected: Set<String> = [
            "shortestPathsForAllPairs()", "shortestPathsForAllPairs(using:)", "shortestPathsForAllPairs(repeating:)",
        ]
        #if !CORE_COMPLETIONS
            expected.insert("shortestPathsForAllPairs(weight:)")
        #endif
        #expect(names == expected)
        let lazyMenu = try completions(in: "func test(_ graph: WeightedGraph<Int, UInt>) { _ = graph.lazy.1️⃣ }")
        let rows = lazyMenu.filter { $0.baseName.hasSuffix("ForAllPairs") }.map(\.name)
        #expect(rows.sorted() == [
            "shortestDistancesForAllPairs()", "shortestDistancesForAllPairs(repeating:)",
            "shortestPathsForAllPairs()", "shortestPathsForAllPairs(repeating:)",
        ])
    }

    @Test func queriesFollowGraphCapabilities() throws {
        func members(_ protocols: String, hashableEdges: Bool = false) throws -> Set<String> {
            let edges = hashableEdges ? ", G.EdgeDescriptor: Hashable" : ""
            let source = """
                func use<G: \(protocols)>(_ graph: G) where G.VertexDescriptor: Hashable\(edges) {
                    _ = graph.1️⃣
                }
                """
            return Set(try completions(in: source).filter { $0.module == "Graphs" }.map(\.baseName))
        }

        let outgoing = try members("IncidenceGraph")
        let vertices = "IncidenceGraph & VertexListGraph"
        let listed = try members(vertices)
        let network = vertices + " & EdgeListGraph"
        let opaqueEdges = try members(network)
        let hashableEdges = try members(network, hashableEdges: true)
        for names in [outgoing, listed, opaqueEdges, hashableEdges] {
            #expect(names.isSuperset(of: ["shortestPath", "traverse", "search", "shortestDistances"]))
        }
        #expect(!outgoing.contains("shortestPathsForAllPairs"))
        #expect(listed.contains("shortestPathsForAllPairs"))
        #expect(!outgoing.contains("diameter"))
        #expect(!outgoing.contains("maximumFlow"))
        #expect(!listed.contains("maximumFlow"))
        let rows = try members(vertices, hashableEdges: true)
        #expect(!opaqueEdges.contains("maximumFlow"))
        #if FULL_COMPLETIONS
            #expect(listed.contains("diameter"))
            #expect(rows.contains("maximumFlow"))
            #expect(hashableEdges.contains("maximumFlow"))
        #else
            #expect(!listed.contains("diameter"))
            #expect(!rows.contains("maximumFlow"))
            #expect(!hashableEdges.contains("maximumFlow"))
        #endif
    }

    @Test func distanceMetricsRequireAnalysis() throws {
        let client = "func use(_ graph: WeightedGraph<Int, UInt>) { _ = graph.1️⃣ }"
        let names = Set(try completions(in: client).filter { $0.module == "Graphs" }.map(\.baseName))
        let metrics: Set<String> = ["eccentricity", "eccentricities", "radius", "diameter"]
        #if FULL_COMPLETIONS
            #expect(names.isSuperset(of: metrics))
        #else
            #expect(names.isDisjoint(with: metrics))
        #endif
    }

    @Test func directOperationsReplaceTheQueryGroups() throws {
        let client = "func use(_ graph: WeightedGraph<Int, UInt>) { _ = graph.1️⃣ }"
        let root = try completions(in: client).filter { $0.module == "Graphs" }
        let groups: Set<String> = ["from", "fromAnyOf", "allPairs", "components", "distanceMetrics", "flow", "eulerian", "hamiltonian", "products"]
        #expect(groups.isDisjoint(with: root.map(\.baseName)))
        #expect(root.contains { $0.name == "shortestPath(fromAnyOf:to:)" })
        #expect(root.contains { $0.name == "shortestPath(from:to:)" })
        #expect(root.contains { $0.name == "shortestPathsForAllPairs(using:)" })
        #expect(root.contains { $0.name == "shortestDistance(from:to:)" })
        #expect(root.contains { $0.name == "shortestDistance(from:until:)" })
        #expect(root.contains { $0.name == "shortestDistances(from:)" })
        #expect(root.contains { $0.name == "shortestDistance(fromAnyOf:to:)" })
        #expect(root.contains { $0.name == "shortestDistance(fromAnyOf:until:)" })
        #expect(root.contains { $0.name == "shortestDistances(fromAnyOf:)" })
        #expect(root.contains { $0.name == "shortestDistance(fromAnyOf:until:storingIn:)" })

        #if CORE_COMPLETIONS
            #expect(!root.contains { $0.name == "shortestPath(fromAnyOf:to:weight:)" })
        #else
            #expect(root.contains { $0.name == "shortestPath(fromAnyOf:to:weight:)" })
        #endif
    }

    private func check(_ declaration: String, on graph: String = "graph") throws {
        let source = "\(declaration) { _ = \(graph).shortestPath(from: 0, to: 1, using: .1️⃣) }"
        let choices = try completions(in: source).filter(\.isStaticMethod).map(\.baseName)
        #expect(choices.contains("bfs"))
        #expect(!choices.contains("prim"))
        #expect(!choices.contains("kruskal"))
        #if CORE_COMPLETIONS
            #expect(!choices.contains("dijkstra"))
        #else
            #expect(choices.contains("dijkstra"))
        #endif
    }

    #if FULL_COMPLETIONS
        @Test func outgoingCentrality() throws {
            let choices = try completions(
                in: """
                    func rank<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
                        _ = graph.centrality(using: .1️⃣)
                    }
                    """
            ).filter(\.isStaticMethod).map(\.name)
            #expect(choices.contains("eigenvector()"))
            #expect(choices.contains("eigenvector(maxIterations:tolerance:)"))

            func rank<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
                _ = graph.centrality(using: .eigenvector())
                _ = graph.centrality(using: .eigenvector(maxIterations: 2, tolerance: 0))
            }
            rank(InlineGraph(edges: [(0, 1), (1, 0)]))
        }
    #endif

    @Test func recordedRouteOnAnEquatableVisit() throws {
        for constraint in ["Equatable", "Hashable"] {
            let code = "func read<R: ShortestPathResult>(_ visit: R) where R.Vertex: \(constraint) { _ = visit.1️⃣ }"
            let menu = try completions(in: code).filter { $0.module == "Graphs" && $0.baseName == "recordedPath" }
            #expect(menu.map(\.name) == ["recordedPath(to:in:)"])
        }
    }

    @Test func paths() throws {
        try check("func test(_ graph: InlineGraph<Int, SimpleEdge<Int>>)")
        try check("func test(_ graph: WeightedGraph<Int, Int>)")
        try check("func test(_ graph: WeightedGraph<Int, UInt>)")
        try check("func test<G: IncidenceGraph>(_ graph: G) where G.VertexDescriptor == Int")
        try check("func test(_ graph: WeightedGraph<Int, UInt>)", on: "graph.filterEdges { _ in true }")
    }

    @Test func hierarchyNeedsAVertexListAndOutgoingEdges() throws {
        func offersHierarchy(_ constraints: String) throws -> Bool {
            let client = "func run<G: \(constraints)>(_ graph: G) where G.VertexDescriptor: Hashable"
            return try completions(in: "\(client) { _ = graph.1️⃣ }").contains { $0.baseName == "contractionHierarchy" }
        }

        #expect(try !offersHierarchy("IncidenceGraph"))
        #if CORE_COMPLETIONS
            #expect(try !offersHierarchy("IncidenceGraph & VertexListGraph"))
        #else
            #expect(try offersHierarchy("IncidenceGraph & VertexListGraph"))
        #endif
    }

    @Test func graphProducts() throws {
        let client = "func use<G: IncidenceGraph>(_ graph: G) where G.VertexDescriptor: Hashable { _ = graph.1️⃣ }"
        let names = Set(try completions(in: client).filter { $0.module == "Graphs" }.map(\.baseName))
        let products: Set<String> = ["cartesianProduct", "tensorProduct", "strongProduct", "lexicographicProduct"]
        #if CORE_COMPLETIONS
            #expect(names.isDisjoint(with: products))
        #else
            #expect(names.isSuperset(of: products))
        #endif
    }

    @Test func randomModelsOnAMutableGraph() throws {
        let client = "func run<G: RandomGraphConstructible>(_ type: G.Type) where G.VertexDescriptor: Hashable"
        let menu = try completions(in: "\(client) { _ = G.randomGraph(vertexCount: 6, using: .1️⃣) }")
        let models = Set(menu.filter(\.isStaticMethod).map(\.baseName))
        let factories = try completions(in: "\(client) { _ = G.1️⃣ }").map(\.baseName)
        #if FULL_COMPLETIONS
            #expect(models == ["barabasiAlbert", "erdosRenyi", "independentEdges", "wattsStrogatz"])
            #expect(factories.contains("randomScaleFreeGraph"))
        #else
            #expect(models.isEmpty)
            #expect(!factories.contains("randomScaleFreeGraph"))
        #endif
    }

    @Test func modifiers() throws {
        func observe<G: IncidenceGraph & VertexListGraph>(_ graph: G) -> Bool where G.VertexDescriptor == Int {
            var receivedEvent = false
            _ = graph.shortestPath(from: 0, to: 1, using: .bfs().observing { _ in receivedEvent = true })
            return receivedEvent
        }
        #expect(observe(InlineGraph<Int, SimpleEdge<Int>>(edges: [(0, 1)])))

        let choices = try completions(
            in: """
                func test<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                    _ = graph.shortestPath(from: 0, to: 1, using: .bfs().1️⃣)
                }
                """
        ).map(\.baseName)
        #expect(choices.contains("observing"))
        #expect(!choices.contains("prim"))
    }

    @Test func edgeStorageFactories() throws {
        let members = try completions(in: "let graph = AdjacencyList.with(edges: .1️⃣)").filter(\.isStaticMethod)
        let choices = Set(members.map(\.name)).intersection(["ordered()", "csr()", "coo()", "binary()"])
        #if FULL_COMPLETIONS
            #expect(choices == ["ordered()", "csr()", "coo()", "binary()"])
        #else
            #expect(choices == ["ordered()"])
        #endif
    }

    @Test func edgeListPlanarity() throws {
        let client = "func test<G: IncidenceGraph & EdgeListGraph>(_ graph: G) where G.VertexDescriptor: Hashable"
        let members = try completions(in: "\(client) { _ = graph.1️⃣ }").map(\.name)
        #expect(members.contains("isPlanar(using:)"))
        #expect(!members.contains("planarEmbedding()"))
        #expect(!members.contains("planarDrawing()"))
        let strategies = try completions(in: "\(client) { _ = graph.isPlanar(using: .1️⃣) }").filter(\.isStaticMethod).map(\.baseName)
        #if CORE_COMPLETIONS
            #expect(!members.contains("isPlanar()"))
            #expect(!strategies.contains("leftRight"))
            #expect(!strategies.contains("eulerFormula"))
        #else
            #expect(members.contains("isPlanar()"))
            #expect(strategies.contains("leftRight"))
            #expect(strategies.contains("eulerFormula"))

            func check<G: IncidenceGraph & EdgeListGraph>(_ graph: G) -> Bool where G.VertexDescriptor: Hashable {
                graph.isPlanar() && graph.isPlanar(using: .leftRight()) && graph.isPlanar(using: .eulerFormula())
            }
            #expect(check(InlineGraph<Int, SimpleEdge<Int>>(edges: [(0, 1)])))
        #endif
    }

    @Test func savedTopologicalOrder() throws {
        let members = Set(try completions(in: "func use(_ order: TopologicalSortResult<Int>) { _ = order.1️⃣ }").map(\.name))
        #expect(members.contains("verify(in:)"))
        #expect(members.contains("acyclicView(in:)"))
        let queries: Set<String> = ["generations(in:)", "generationsResult(in:)", "longestPath(in:weight:)", "transitiveReduction(in:)"]
        #if CORE_COMPLETIONS
            #expect(members.isDisjoint(with: queries))
        #else
            #expect(queries.isSubset(of: members))
        #endif
    }
}
