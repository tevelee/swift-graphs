import Graphs
import PropertyBased
import Testing

/// The rules of the "Numbers and overflow" guide, checked by asking the same question with narrow and with wide weights.
///
/// One or two edges are enough for a total that does not fit the narrow type. `narrowIntegerDistancesMatchWideReference` and
/// `signedIntegerDistancesMatchWideReference` compare the distances of more strategies with an independent reference.
@Suite(.replaySeed)
struct NarrowWeightProperties {
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        /// The cost of every route a query returns, added up in `Int`.
        private func routeCosts<W: FixedWidthInteger & NonnegativeWeight & Sendable>(
            _ built: Built,
            from source: Built.Vertex,
            to target: Built.Vertex,
            as _: W.Type
        ) -> [String: [Int]] where W.Distance == W {
            let graph = built.graph
            let weight = CostDefinition<AdjacencyList, W> { edge, _ in W(built.spec.arcs[built.id(edge)].weight) }
            func path(_ strategy: some ShortestPathAlgorithm<AdjacencyList>) -> [Int] {
                graph.shortestPath(from: source, to: target, using: strategy).map { [built.cost($0)] } ?? []
            }
            let tied = graph.allShortestPaths(from: source, to: target, using: .dijkstra(weight: weight).recordingAllPredecessors())
            var costs = [
                "dijkstra": path(.dijkstra(weight: weight)),
                "uniformCostSearch": path(.uniformCostSearch(weight: weight)),
                "bidirectionalDijkstra": path(.bidirectionalDijkstra(weight: weight)),
                "aStar": path(.aStar(weight: weight, heuristic: .uniform(0))),
                "idaStar": path(.idaStar(weight: weight, heuristic: .uniform(0))),
                "bellmanFord": path(.bellmanFord(weight: weight)),
                "spfa": path(.spfa(weight: weight)),
                "yen": graph.kShortestPaths(from: source, to: target, k: 5, using: .yen(weight: weight)).map(built.cost),
                "tied routes": tied.map(built.cost),
            ]
            #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
                let landmarks = graph.landmarks(graph.vertices().prefix(2), weight: weight).heuristic(to: target)
                func planned(_ path: GraphPath<Built.Vertex, Built.Edge>?) -> [Int] { path.map { [built.cost($0)] } ?? [] }
                func best(_ solutions: some Sequence<PathSolution<Built.Vertex, Built.Edge, W>>) -> [Int] { planned(Array(solutions).last?.path) }
                costs["landmarks"] = path(.aStar(weight: weight, heuristic: landmarks))
                costs["anytimeAStar"] = best(graph.pathSolutions(from: source, to: target, using: .anytimeAStar(weight: weight, heuristic: landmarks)))
                costs["araStar"] = best(graph.pathSolutions(from: source, to: target, using: .araStar(weight: weight, heuristic: landmarks)))
                costs["dStarLite"] = planned(graph.planner(from: source, to: target, using: .dStarLite(weight: weight)).path())
                costs["lpaStar"] = planned(graph.planner(from: source, to: target, using: .lpaStar(weight: weight)).path())
                costs["heldKarp"] = planned(graph.shortestRoute(from: source, visiting: [target], using: .heldKarp(weight: weight))?.path)
                costs["twoOpt"] = planned(graph.shortestRoute(from: source, visiting: [target], using: .twoOpt(weight: weight))?.path)
            #endif
            return costs
        }

        @Test func routesThatDoNotFitAreLeftOut() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 255), GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                let built = Built(spec)
                let source = built.vertices[a % spec.vertexCount]
                let target = built.vertices[b % spec.vertexCount]
                let narrow = routeCosts(built, from: source, to: target, as: UInt8.self)
                for (query, costs) in routeCosts(built, from: source, to: target, as: UInt.self) {
                    #expect(narrow[query] == costs.filter { $0 <= UInt8.max }, "\(query)")
                }
            }
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        /// A negative weight can bring a sum back into range, so the partial sums must stay exact.
        @Test func acyclicRoutesThatDoNotFitAreLeftOut() async {
            let input = GraphGen.graph(weights: -128 ... 127, loops: false)
            await propertyCheck(count: iterations, input: input, GraphGen.vertex, GraphGen.vertex) { generated, a, b in
                let arcs = generated.arcs.map { Arc(source: min($0.source, $0.target), target: max($0.source, $0.target), weight: $0.weight) }
                let built = Built(GraphSpec(vertexCount: generated.vertexCount, arcs: arcs))
                let source = built.vertices[min(a, b) % generated.vertexCount]
                let target = built.vertices[max(a, b) % generated.vertexCount]
                func costs<W: FixedWidthInteger & Sendable>(as _: W.Type) -> [String: Int?] {
                    let weight = CostDefinition<AdjacencyList, W> { edge, _ in W(arcs[built.id(edge)].weight) }
                    let graph = built.graph
                    return [
                        "shortest": graph.shortestPath(from: source, to: target, using: .dag(weight: weight)).map(built.cost),
                        "longest": graph.longestPath(from: source, to: target, weight: weight).map(built.cost),
                        "critical path": graph.longestPath(weight: weight).map(built.cost),
                        "critical path in a saved order": graph.topologicalSort(using: .kahn()).longestPath(in: graph, weight: weight).map(built.cost),
                    ]
                }
                let narrow = costs(as: Int8.self)
                for (query, cost) in costs(as: Int.self) {
                    #expect(narrow[query] == cost.flatMap { Int8(exactly: $0) == nil ? nil : $0 }, "\(query)")
                }
            }
        }

        /// The edges to remove have no total, so they are found whether or not their weights add up within the type.
        @Test func brokenCyclesDoNotDependOnTheWeightType() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 255)) { spec in
                let built = Built(spec)
                func edges<W: FixedWidthInteger & NonnegativeWeight & Sendable>(as _: W.Type) -> [Int] {
                    let weight = CostDefinition<AdjacencyList, W> { edge, _ in W(spec.arcs[built.id(edge)].weight) }
                    return built.graph.edgesBreakingCycles(weight: weight).map(built.id)
                }
                #expect(edges(as: UInt8.self) == edges(as: UInt.self))
            }
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        /// A total that does not fit stops the program, so this skips those. See `aTotalThatDoesNotFitStopsTheProgram`.
        @Test func totalsThatFitMatchWideWeights() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 255), GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                let built = Built(spec)
                let (s, t) = (a % spec.vertexCount, b % spec.vertexCount)
                func totals<W: FixedWidthInteger & NonnegativeWeight & Sendable>(as _: W.Type) -> [String: Int] {
                    let weight = CostDefinition<AdjacencyList, W> { edge, _ in W(spec.arcs[built.id(edge)].weight) }
                    let undirected = built.graph.undirected()
                    let sharedWeight = undirected.costFromBase(weight)
                    var result: [String: Int] = [:]
                    if spec.minimumForestWeight <= UInt8.max {
                        result["kruskal"] = undirected.minimumSpanningForest(using: .kruskal(weight: sharedWeight)).totalWeight.map(Int.init)
                        result["prim"] = undirected.minimumSpanningForest(using: .prim(weight: sharedWeight)).totalWeight.map(Int.init)
                        result["boruvka"] = undirected.minimumSpanningForest(using: .boruvka(weight: sharedWeight)).totalWeight.map(Int.init)
                    }
                    if spec.vertexCount > 1, spec.globalMinimumCut <= UInt8.max {
                        result["stoerWagner"] = undirected.minimumCut(weight: sharedWeight).map { Int($0.cutWeight) }
                    }
                    if s != t, spec.minimumCutCapacity(from: s, to: t) <= UInt8.max {
                        let (source, sink) = (built.vertices[s], built.vertices[t])
                        result["fordFulkerson"] = Int(built.graph.maximumFlow(from: source, to: sink, using: .fordFulkerson(capacity: weight)).flowValue)
                        result["edmondsKarp"] = Int(built.graph.maximumFlow(from: source, to: sink, using: .edmondsKarp(capacity: weight)).flowValue)
                        result["dinic"] = Int(built.graph.maximumFlow(from: source, to: sink, using: .dinic(capacity: weight)).flowValue)
                    }
                    return result
                }
                #expect(totals(as: UInt8.self) == totals(as: UInt.self))
            }
        }

        /// The cheapest flow over roads that each carry one unit.
        @Test func flowCostsThatFitMatchWideCosts() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 127), GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                let built = Built(spec)
                let (source, sink) = (built.vertices[a % spec.vertexCount], built.vertices[b % spec.vertexCount])
                guard source != sink else { return }
                func flow<W: FixedWidthInteger & SignedInteger & Sendable>(as _: W.Type) -> [Int] {
                    let cost = CostDefinition<AdjacencyList, W> { edge, _ in W(spec.arcs[built.id(edge)].weight) }
                    let result = built.graph.minimumCostFlow(from: source, to: sink, capacity: .uniform(1), unitCost: cost)
                    return [Int(result.flowValue), Int(result.totalCost)]
                }
                let wide = flow(as: Int.self)
                guard wide[1] <= Int8.max else { return }
                #expect(flow(as: Int8.self) == wide)
            }
        }

        /// A matching has no total, so it exists whether or not its costs add up within the type.
        @Test func assignmentsDoNotDependOnTheCostType() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 24, weights: -128 ... 127)) { spec in
                let built = Built(GraphSpec(vertexCount: spec.vertexCount, arcs: spec.arcs.filter { ($0.source + $0.target) % 2 == 1 }))
                guard let sides = built.graph.bipartiteView(partition: { built.id($0) % 2 == 0 ? .left : .right }) else { return }
                func totals<W: FixedWidthInteger & SignedInteger & Sendable>(as _: W.Type) -> [[Int]] {
                    let cost = sides.costFromBase(CostDefinition<AdjacencyList, W> { edge, _ in W(built.spec.arcs[built.id(edge)].weight) })
                    return [sides.maximumMatching(using: .hungarian(minimizing: cost)), sides.maximumMatching(using: .hungarian(maximizing: cost))]
                        .map { [$0.matchingSize, $0.matchingEdges.reduce(0) { $0 + built.spec.arcs[built.id($1)].weight }] }
                }
                #expect(totals(as: Int8.self) == totals(as: Int.self))
            }
        }

        /// Sums of costs near the ends of a 64-bit type don't fit it, and neighboring costs make many totals almost equal.
        ///
        /// The search adds costs as machine words while 16 · left vertices · widest cost fits in `UInt`, so this also draws
        /// costs at that limit and right after it.
        @Test func assignmentsWithHugeCostsMatchEveryMatchingTriedInTurn() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 24, weights: 0 ... 7)) { spec in
                let leftVertices = UInt(spec.vertexCount + 1) / 2
                let limit = Int(UInt.max / (16 * leftVertices))
                checkAssignments(spec, costs: [Int.max, Int.max - 1, Int.max / 2, 1, 0, -1, Int.min + 1, Int.min])
                checkAssignments(spec, costs: [UInt.max, UInt.max - 1, UInt.max - 2, UInt.max / 2 + 1, UInt.max / 2, 2, 1, 0])
                checkAssignments(spec, costs: [limit, limit - 1, limit / 2, 1, 0, -1, 1 - limit, -limit])
                checkAssignments(spec, costs: [limit + 1, limit, limit / 2, 1, 0, -1, -limit, -limit - 1])
            }
        }

        /// The large, intermediate and subnormal contributions can be counted separately. No matching
        /// in these graphs has enough edges to outweigh even one unit of the next larger size.
        @Test func assignmentsWithWidelySeparatedCostsMatchEveryMatchingTriedInTurn() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 24, weights: 0 ... 6)) { spec in
                let large = Double.greatestFiniteMagnitude
                let tiny = Double.leastNonzeroMagnitude
                // A power of two needs one bit. A rounded decimal needs many more.
                for middle in [1.0, 1.1] {
                    let costs = [-large, -middle, -tiny, 0, tiny, middle, large]
                    checkAssignments(spec, costs: costs) { indices in
                        [large, middle, tiny].map { unit in
                            indices.reduce(0) { count, index in
                                count + (costs[index] == unit ? 1 : 0) - (costs[index] == -unit ? 1 : 0)
                            }
                        }
                    }
                }
            }
        }

        private func checkAssignments<W: FixedWidthInteger & Sendable>(_ generated: GraphSpec, costs: [W]) {
            // Add the upper and lower halves separately so neither sum overflows.
            checkAssignments(generated, costs: costs) { indices in
                let upper = indices.reduce(0) { $0 + Int(costs[$1] >> 32) }
                let lower = indices.reduce(0) { $0 + Int(costs[$1] & 0xFFFF_FFFF) }
                return [upper + (lower >> 32), lower & 0xFFFF_FFFF]
            }
        }

        /// Each generated weight stands for one of the costs.
        private func checkAssignments<W: Numeric & Comparable>(_ generated: GraphSpec, costs: [W], score: ([Int]) -> [Int]) {
            let arcs = generated.arcs.filter { ($0.source + $0.target) % 2 == 1 }
            let built = Built(GraphSpec(vertexCount: generated.vertexCount, arcs: arcs))
            guard let sides = built.graph.bipartiteView(partition: { built.id($0) % 2 == 0 ? .left : .right }) else { return }
            func total(_ ids: [Int]) -> [Int] {
                score(ids.map { arcs[$0].weight })
            }
            func shareAnEnd(_ first: Int, _ second: Int) -> Bool {
                let ends = [arcs[first].source, arcs[first].target]
                return ends.contains(arcs[second].source) || ends.contains(arcs[second].target)
            }
            var matchings: [[Int]] = [[]]
            for id in arcs.indices {
                let extensible = matchings.filter { matching in !matching.contains { shareAnEnd($0, id) } }
                matchings += extensible.map { $0 + [id] }
            }
            let size = matchings.map(\.count).max() ?? 0
            let totals = matchings.filter { $0.count == size }.map(total).sorted { $0.lexicographicallyPrecedes($1) }

            let cost = sides.costFromBase(CostDefinition<AdjacencyList, W> { edge, _ in costs[arcs[built.id(edge)].weight] })
            func check(_ strategy: Hungarian<BipartiteGraphView<AdjacencyList>, W>, _ best: [Int]?, _ goal: String) {
                let assignment = sides.maximumMatching(using: strategy).matchingEdges.map(built.id).sorted()
                #expect(matchings.contains(assignment), "\(goal) with \(costs)")
                #expect(assignment.count == size && total(assignment) == best, "\(goal) with \(costs)")
            }
            check(.hungarian(minimizing: cost), totals.first, "cheapest")
            check(.hungarian(maximizing: cost), totals.last, "most valuable")
        }
    #endif
}
