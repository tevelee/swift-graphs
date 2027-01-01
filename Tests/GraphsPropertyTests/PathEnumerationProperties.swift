#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import PropertyBased
    import Testing

    /// Route enumerations checked against an independent list of every loopless route.
    ///
    /// A route is a sequence of edges, so parallel edges give different routes through the same vertices.
    @Suite(.replaySeed)
    struct PathEnumerationProperties {
        #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
            @Test func paretoLabelsMatchNondominatedLooplessRoutes() async {
                let graphs = GraphGen.graph(edges: 0 ... 12, weights: 0 ... 4)
                await propertyCheck(count: iterations, input: graphs, GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                    let source = a % spec.vertexCount
                    let target = b % spec.vertexCount
                    let graph = SinglePassGraph(spec)
                    // Opposing costs make it possible to keep several labels at a merge.
                    let time = CostDefinition<SinglePassGraph, UInt>.edge { UInt(spec.arcs[$0].weight) }
                    let fare = CostDefinition<SinglePassGraph, UInt>.edge { UInt(4 - spec.arcs[$0].weight) }
                    let paths = Array(graph.paretoPaths(from: source, to: target, using: .multiObjectiveDijkstra(minimizing: time, fare)))
                    let routes = source == target ? [[]] : spec.looplessRoutes(from: source, to: target)
                    func costs(_ edges: [Int]) -> [UInt] {
                        let total = edges.reduce(0) { $0 + spec.arcs[$1].weight }
                        return [UInt(total), UInt(4 * edges.count - total)]
                    }
                    let vectors = Set(routes.map(costs))
                    let expected = vectors.filter { candidate in
                        !vectors.contains { $0 != candidate && $0[0] <= candidate[0] && $0[1] <= candidate[1] }
                    }
                    #expect(!graph.reopened)
                    #expect(paths.map(\.costs) == expected.sorted { $0.lexicographicallyPrecedes($1) })
                    for path in paths {
                        #expect(routes.contains(path.path.edges))
                        #expect(costs(path.path.edges) == path.costs)
                    }
                }
            }
        #endif

        @Test func singlePassDFSUsesEveryLooplessRouteInInputOrder() async {
            let graphs = GraphGen.graph(edges: 0 ... 12, weights: 0 ... 4)
            await propertyCheck(count: iterations, input: graphs, GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                let source = a % spec.vertexCount
                let target = b % spec.vertexCount
                let routes = spec.looplessRoutes(from: source, to: target)
                let input = SinglePassGraph(spec)
                let paths = Array(input.allPaths(from: source, to: target).map(\.edges))
                #expect(paths == routes)
                #expect(!input.reopened)
            }
        }

        @Test func singlePassYenRanksEveryLooplessRouteByCost() async {
            let graphs = GraphGen.graph(edges: 0 ... 12, weights: 0 ... 4)
            await propertyCheck(count: iterations, input: graphs, GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                let source = a % spec.vertexCount
                let target = b % spec.vertexCount
                guard source != target else { return }
                let routes = spec.looplessRoutes(from: source, to: target)
                let ranked = SinglePassGraph(spec)
                let weight = CostDefinition<SinglePassGraph, UInt>.edge { UInt(spec.arcs[$0].weight) }
                let result = Array(ranked.allPaths(from: source, to: target, using: .yen(weight: weight)).map(\.edges))
                func cost(_ edges: [Int]) -> Int { edges.reduce(0) { $0 + spec.arcs[$1].weight } }
                #expect(result.map(cost) == routes.map(cost).sorted())
                #expect(Set(result) == Set(routes))
                #expect(!ranked.reopened)
            }
        }

        /// Yen's routes cost exactly as much as the cheapest `k` loopless routes.
        @Test func yenReturnsTheCheapestLooplessRoutes() async {
            let graphs = GraphGen.graph(edges: 0 ... 12)
            let routeCount = Gen.int(in: 1 ... 8)
            await propertyCheck(count: iterations, input: graphs, GraphGen.vertex, GraphGen.vertex, routeCount) { spec, a, b, k in
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                guard s != t else { return }
                let built = Built(spec)
                let paths = built.graph.kShortestPaths(from: built.vertices[s], to: built.vertices[t], k: k, using: .yen(weight: .nonnegative(built.weight)))
                let routes = spec.looplessRoutes(from: s, to: t)
                let expected = Array(routes.map { $0.reduce(0) { $0 + spec.arcs[$1].weight } }.sorted().prefix(k))
                let actual = paths.map(built.cost)
                let problems = paths.compactMap { path -> String? in
                    if let problem = built.walkProblem(path, from: s, to: t) { return problem }
                    let vertices = path.vertices.map(built.id)
                    return Set(vertices).count == vertices.count ? nil : "route \(vertices) repeats a vertex"
                }
                let distinct = Set(paths.map { $0.edges.map(built.id) }).count == paths.count
                verify(
                    actual == expected && problems.isEmpty && distinct,
                    else: Counterexample(
                        summary: "Yen's routes are not the \(k) cheapest loopless routes",
                        call: "graph.kShortestPaths(from: v[\(s)], to: v[\(t)], k: \(k), using: .yen(weight: .nonnegative(.property(\\.weight))))",
                        spec: spec,
                        expected: "costs \(expected) out of \(routes.count) loopless routes",
                        actual: "costs \(actual): " + paths.map(built.describe).joined(separator: "; ")
                            + (problems.isEmpty ? "" : "; \(problems.joined(separator: "; "))") + (distinct ? "" : "; a route is repeated"),
                        assertion: "result.count == \(expected.count)"
                    )
                )
            }
        }

        /// Backtracking Dijkstra lists every loopless route of minimum cost once, and no other route. Weights
        /// include 0, so ties and zero-cost cycles are common. From a vertex to itself the only such route is
        /// the empty one, as `shortestPath` returns.
        @Test func allShortestPathsListEveryCheapestLooplessRoute() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 12), GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                let built = Built(spec)
                let paths = built.graph.allShortestPaths(from: built.vertices[s], to: built.vertices[t], weight: .nonnegative(built.weight))
                let cost = { (route: [Int]) in route.reduce(0) { $0 + spec.arcs[$1].weight } }
                let routes = s == t ? [[]] : spec.looplessRoutes(from: s, to: t)
                let cheapest = routes.map(cost).min()
                let expected = routes.filter { cost($0) == cheapest }
                let actual = paths.map { $0.edges.map(built.id) }
                let problems = paths.compactMap { built.walkProblem($0, from: s, to: t) }
                verify(
                    actual.count == expected.count && Set(actual) == Set(expected) && problems.isEmpty,
                    else: Counterexample(
                        summary: "allShortestPaths does not list every cheapest loopless route exactly once",
                        call: "graph.allShortestPaths(from: v[\(s)], to: v[\(t)], weight: .nonnegative(.property(\\.weight)))",
                        spec: spec,
                        expected: "\(expected.count) routes of cost \(cheapest.map(String.init) ?? "none") by edge: "
                            + "\(expected.sorted { $0.lexicographicallyPrecedes($1) })",
                        actual: "\(actual.count) routes by edge: \(actual.sorted { $0.lexicographicallyPrecedes($1) })"
                            + (problems.isEmpty ? "" : "; \(problems.joined(separator: "; "))"),
                        assertion: "result.count == \(expected.count)"
                    )
                )
            }
        }

        /// With a condition, backtracking Dijkstra lists every loopless route of minimum cost that ends at a
        /// vertex meeting the condition, as documented: the empty route when the source meets it.
        @Test func allShortestPathsUntilListEveryCheapestRouteToAMatch() async {
            let masks = Gen.int(in: 1 ... 127)
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 12), GraphGen.vertex, masks) { spec, a, mask in
                let s = a % spec.vertexCount
                let matches = spec.vertices.filter { mask >> $0 & 1 == 1 }
                let built = Built(spec)
                let targets = Set(matches.map { built.vertices[$0] })
                let paths = built.graph.allShortestPaths(from: built.vertices[s], until: { targets.contains($0) }, weight: .nonnegative(built.weight))
                let cost = { (route: [Int]) in route.reduce(0) { $0 + spec.arcs[$1].weight } }
                let routes = matches.flatMap { t in t == s ? [[]] : spec.looplessRoutes(from: s, to: t) }
                let cheapest = routes.map(cost).min()
                let expected = routes.filter { cost($0) == cheapest }
                let actual = paths.map { $0.edges.map(built.id) }
                let ends = paths.map { $0.vertices.last.map(built.id) ?? s }
                let wellFormed = paths.indices.allSatisfy { i in built.walkProblem(paths[i], from: s, to: ends[i]) == nil && matches.contains(ends[i]) }
                verify(
                    actual.count == expected.count && Set(actual) == Set(expected) && wellFormed,
                    else: Counterexample(
                        summary: "allShortestPaths(until:) does not list every cheapest loopless route to a match exactly once",
                        call:
                            "graph.allShortestPaths(from: v[\(s)], until: { \(matches.map { "v[\($0)]" }).contains($0) }, "
                            + "weight: .nonnegative(.property(\\.weight)))",
                        spec: spec,
                        expected: "\(expected.count) routes of cost \(cheapest.map(String.init) ?? "none") by edge: "
                            + "\(expected.sorted { $0.lexicographicallyPrecedes($1) })",
                        actual: "\(actual.count) routes by edge: \(actual.sorted { $0.lexicographicallyPrecedes($1) })"
                            + (wellFormed ? "" : "; a route is not a walk from v[\(s)] to a match"),
                        assertion: "result.count == \(expected.count)"
                    )
                )
            }
        }

        /// Depth-first enumeration lists every loopless route once, and only those within `maxLength` edges when given.
        /// From a vertex to itself it lists the cycles through the vertex.
        @Test func allPathsListsEveryLooplessRouteOnce() async {
            let limit = Gen.int(in: -1 ... 4)
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 12), GraphGen.vertex, GraphGen.vertex, limit) { spec, a, b, pick in
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                let maxLength = pick < 0 ? nil : pick
                let built = Built(spec)
                let paths = Array(built.graph.allPaths(from: built.vertices[s], to: built.vertices[t], maxLength: maxLength))
                let actual = paths.map { $0.edges.map(built.id) }
                let expected = spec.looplessRoutes(from: s, to: t).filter { route in maxLength.map { route.count <= $0 } ?? true }
                let problems = paths.compactMap { built.walkProblem($0, from: s, to: t) }
                let call = "Array(graph.allPaths(from: v[\(s)], to: v[\(t)]" + (maxLength.map { ", maxLength: \($0)))" } ?? "))")
                verify(
                    actual.count == expected.count && Set(actual) == Set(expected) && problems.isEmpty,
                    else: Counterexample(
                        summary: "allPaths does not list every loopless route exactly once",
                        call: call,
                        spec: spec,
                        expected: "\(expected.count) routes by edge: \(expected.sorted { $0.lexicographicallyPrecedes($1) })",
                        actual: "\(actual.count) routes by edge: \(actual.sorted { $0.lexicographicallyPrecedes($1) })"
                            + (problems.isEmpty ? "" : "; \(problems.joined(separator: "; "))"),
                        assertion: "result.count == \(expected.count)"
                    )
                )
            }
        }
    }
#endif
