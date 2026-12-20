#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Foundation
    import GraphChecks
    import Graphs
    import PropertyBased
    import Testing

    /// Shortest-path strategies checked against a Bellman–Ford pass over the generated edge list,
    /// against each other, and under transformations that must not change the answer.
    @Suite(.replaySeed)
    struct ShortestPathProperties {

        /// Compute distances in Int so overflowing UInt8 detours cannot affect the reference.
        @Test func narrowIntegerDistancesMatchWideReference() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 255), GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                let built = Built(spec)
                let source = built.vertices[s]
                let target = built.vertices[t]
                let weight = CostDefinition<AdjacencyList, UInt8> { edge, _ in UInt8(spec.arcs[built.id(edge)].weight) }
                let expected = spec.distances(from: s)[t].flatMap(UInt8.init(exactly:))
                let graph = built.graph
                let distance = graph.shortestDistances(from: source, using: .dijkstra(weight: weight))[target]
                let bidirectional = BidirectionalDijkstra(on: graph, edgeWeight: weight).shortestPath(from: source, to: target)
                let estimate = graph.shortestDistance(from: source, until: { $0 == target }, using: .aStar(weight: weight, heuristic: .uniform(UInt8.zero)))
                let hierarchy = graph.contractionHierarchy(weight: weight).shortestDistance(from: source, to: target)
                let wanted = expected.map(String.init) ?? "nil"
                func check(_ actual: Int?, _ call: String) {
                    verify(
                        actual == expected.map(Int.init),
                        else: Counterexample(
                            summary: "UInt8 distance disagrees with the wide reference",
                            call: call,
                            spec: spec,
                            expected: wanted,
                            actual: actual.map(String.init) ?? "nil",
                            assertion: "result == \(wanted)",
                            steps: ["let weight = CostDefinition<AdjacencyList, UInt8> { edge, graph in UInt8(graph[edge].weight) }"]
                        )
                    )
                }
                check(distance.map(Int.init), "graph.shortestDistances(from: v[\(s)], using: .dijkstra(weight: weight))[v[\(t)]]")
                check(
                    estimate.map(Int.init),
                    "graph.shortestDistance(from: v[\(s)], until: { $0 == v[\(t)] }, using: .aStar(weight: weight, heuristic: .uniform(UInt8.zero)))"
                )
                check(hierarchy.map(Int.init), "graph.contractionHierarchy(weight: weight).shortestDistance(from: v[\(s)], to: v[\(t)])")
                check(
                    bidirectional.path.map(built.cost),
                    "graph.shortestPath(from: v[\(s)], to: v[\(t)], using: .bidirectionalDijkstra(weight: weight))"
                        + ".map { $0.edges.reduce(0) { $0 + Int(graph[$1].weight) } }"
                )
            }
        }

        /// The signed result can fit even when a cycle or a reweighted route exceeds Int8.max.
        @Test func signedIntegerDistancesMatchWideReference() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: -128 ... 127), GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                let reference = spec.vertices.map { spec.boundedWalks(from: $0, weight: { $0.weight }) }
                guard !reference.contains(where: \.negativeCycle) else { return }
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                let built = Built(spec)
                let graph = built.graph
                let source = built.vertices[s]
                let target = built.vertices[t]
                let weight = CostDefinition<AdjacencyList, Int8> { edge, _ in Int8(spec.arcs[built.id(edge)].weight) }
                let exact = reference[s].cost[t].flatMap(Int8.init(exactly:))
                let expected = exact.map(Cost.finite) ?? .infinite
                let wanted = exact.map { ".finite(\($0))" } ?? ".infinite"
                func check(_ actual: Cost<Int8>?, _ call: String) {
                    verify(
                        actual == expected,
                        else: Counterexample(
                            summary: "Signed distance disagrees with the wide reference",
                            call: call,
                            spec: spec,
                            expected: wanted,
                            actual: String(describing: actual),
                            assertion: "result == \(wanted)",
                            steps: ["let weight = CostDefinition<AdjacencyList, Int8> { edge, graph in Int8(graph[edge].weight) }"]
                        )
                    )
                }
                check(
                    graph.shortestPaths(from: source, using: .bellmanFord(weight: weight)).distance(to: target),
                    "graph.shortestPaths(from: v[\(s)], using: .bellmanFord(weight: weight)).distance(to: v[\(t)])"
                )
                check(
                    graph.shortestPaths(from: source, using: .spfa(weight: weight)).distance(to: target),
                    "graph.shortestPaths(from: v[\(s)], using: .spfa(weight: weight)).distance(to: v[\(t)])"
                )
                check(
                    graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight)).distance(from: source, to: target),
                    "graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight)).distance(from: v[\(s)], to: v[\(t)])"
                )
                check(
                    graph.shortestPathsForAllPairs(using: .johnson(weight: weight)).distance(from: source, to: target),
                    "graph.shortestPathsForAllPairs(using: .johnson(weight: weight)).distance(from: v[\(s)], to: v[\(t)])"
                )
            }
        }

        /// A cycle outside the source's reach affects Johnson but not a single-source search.
        @Test func signedCycleDetectionMatchesBoundedWalks() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: -128 ... 127), GraphGen.vertex) { spec, a in
                let s = a % spec.vertexCount
                let built = Built(spec)
                let graph = built.graph
                let source = built.vertices[s]
                let weight = CostDefinition<AdjacencyList, Int8> { edge, _ in Int8(spec.arcs[built.id(edge)].weight) }
                let cycles = spec.vertices.map { spec.boundedWalks(from: $0, weight: { $0.weight }).negativeCycle }
                func check(_ actual: Bool, _ expected: Bool, _ call: String) {
                    verify(
                        actual == expected,
                        else: Counterexample(
                            summary: "Negative cycle detection disagrees with bounded walks",
                            call: call,
                            spec: spec,
                            expected: String(expected),
                            actual: String(actual),
                            assertion: "result == \(expected)",
                            steps: ["let weight = CostDefinition<AdjacencyList, Int8> { edge, graph in Int8(graph[edge].weight) }"]
                        )
                    )
                }
                check(
                    graph.shortestPaths(from: source, using: .bellmanFord(weight: weight)).hasNegativeCycle,
                    cycles[s],
                    "graph.shortestPaths(from: v[\(s)], using: .bellmanFord(weight: weight)).hasNegativeCycle"
                )
                check(
                    graph.shortestPaths(from: source, using: .spfa(weight: weight)).hasNegativeCycle,
                    cycles[s],
                    "graph.shortestPaths(from: v[\(s)], using: .spfa(weight: weight)).hasNegativeCycle"
                )
                if cycles.contains(true) {
                    check(
                        graph.shortestPathsForAllPairs(using: .johnson(weight: weight)).distances.isEmpty,
                        true,
                        "graph.shortestPathsForAllPairs(using: .johnson(weight: weight)).distances.isEmpty"
                    )
                }
            }
        }

        /// Uniform-cost search visits each reachable vertex once, in nondecreasing distance, and each visit's
        /// distance and route match the reference.
        @Test func uniformCostSearchVisitsByDistance() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex) { spec, a in
                let s = a % spec.vertexCount
                let built = Built(spec)
                let expected = spec.distances(from: s)
                var visits: [String] = []
                var problems: [String] = []
                var last = -1.0
                for visit in built.graph.search(from: built.vertices[s], using: .uniformCostSearch(weight: .nonnegative(built.weight))) {
                    let v = built.id(visit.currentVertex)
                    let distance = visit.currentDistance()
                    let route = visit.edges(in: built.graph)
                    visits.append("v[\(v)] at \(Int(distance))")
                    let walk = Path(source: built.vertices[s], destination: visit.currentVertex, vertices: visit.vertices(in: built.graph), edges: route)
                    if expected[v].map(Double.init) != distance {
                        problems.append("v[\(v)] at \(distance), not \(expected[v].map(String.init) ?? "unreachable")")
                    }
                    if distance < last { problems.append("v[\(v)] after a farther vertex") }
                    if let wrong = built.walkProblem(walk, from: s, to: v) { problems.append("route to v[\(v)]: \(wrong)") }
                    if Double(built.cost(walk)) != distance { problems.append("route to v[\(v)] costs \(built.cost(walk))") }
                    last = distance
                }
                let reachable = spec.vertices.filter { expected[$0] != nil }
                let visited = visits.count
                verify(
                    problems.isEmpty && visited == reachable.count,
                    else: Counterexample(
                        summary: "uniform-cost search does not visit each reachable vertex once by distance",
                        call: "Array(graph.search(from: v[\(s)], using: .uniformCostSearch(weight: .nonnegative(.property(\\.weight))))).count",
                        spec: spec,
                        expected: "\(reachable.count) visits: "
                            + reachable.sorted { expected[$0]! < expected[$1]! }.map { "v[\($0)] at \(expected[$0]!)" }.joined(separator: ", "),
                        actual: "\(visited) visits: \(visits.joined(separator: ", "))" + (problems.isEmpty ? "" : "; \(problems.joined(separator: "; "))"),
                        assertion: "result == \(reachable.count)"
                    )
                )
            }
        }

        /// Dial's buckets give the minimum cost to each reachable vertex for weights within the bound, through the
        /// closure overload and the `.dial` strategy alike, and settle each reachable vertex exactly once.
        @Test func dialDistancesMatchReference() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, Gen.int(in: 0 ... 3)) { spec, a, slack in
                let s = a % spec.vertexCount
                let built = Built(spec)
                let bound = (spec.arcs.map(\.weight).max() ?? 0) + slack
                let arcs = spec.arcs
                let cost = CostDefinition<AdjacencyList, Int> { edge, _ in arcs[built.id(edge)].weight }
                var settled: [Int] = []
                let observation = AlgorithmObservation<DialShortestDistances<AdjacencyList>.Event> { event in
                    if case .vertexExamined(let v) = event { settled.append(built.id(v)) }
                }
                var map = DictionaryPropertyMap<Built.Vertex, Int?>(defaultValue: nil)
                DialShortestDistances(maximumEdgeWeight: bound, weight: cost)
                    .shortestDistances(from: built.vertices[s], in: built.graph, storingIn: &map, observation: observation)
                let closure = built.graph.shortestDistances(
                    from: built.vertices[s],
                    using: .dial(maximumEdgeWeight: bound, weight: .edge { arcs[built.id($0)].weight })
                )
                let expected = spec.distances(from: s)
                let viaStrategy = built.vertices.map { map[$0] }
                let viaClosure = built.vertices.map { closure[$0] }
                let reachable = spec.vertices.filter { expected[$0] != nil }
                let list = { (values: [Int?]) in "[" + values.map { $0.map(String.init) ?? "nil" }.joined(separator: ", ") + "]" }
                verify(
                    viaStrategy == expected && viaClosure == expected && settled.sorted() == reachable,
                    else: Counterexample(
                        summary: "Dial's distances differ from the reference or settle a vertex twice",
                        call: "graph.shortestDistances(from: v[\(s)], using: .dial(maximumEdgeWeight: \(bound), weight: .edge { weights[$0] }))",
                        spec: spec,
                        expected: "distances \(list(expected)), settling \(reachable) once",
                        actual: "strategy \(list(viaStrategy)), closure \(list(viaClosure)), settled \(settled)"
                    )
                )
            }
        }

        /// Searching until a condition holds returns a cheapest route to a nearest matching vertex: the empty
        /// route when the source matches, and nil when no match is reachable.
        @Test func untilSearchesEndAtANearestMatch() async {
            let masks = Gen.int(in: 0 ... 127)
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, masks) { spec, a, mask in
                let s = a % spec.vertexCount
                let matches = spec.vertices.filter { mask >> $0 & 1 == 1 }
                let built = Built(spec)
                let targets = Set(matches.map { built.vertices[$0] })
                let distances = spec.distances(from: s)
                let nearest = matches.compactMap { distances[$0] }.min()
                let condition = "{ \(matches.map { "v[\($0)]" }).contains($0) }"
                let strategies = [
                    (
                        ".dijkstra(weight: .nonnegative(.property(\\.weight)))",
                        built.graph.shortestPath(from: built.vertices[s], until: { targets.contains($0) }, using: .dijkstra(weight: .nonnegative(built.weight)))
                    ),
                    (
                        ".aStar(weight: .nonnegative(.property(\\.weight)), heuristic: .uniform(0))",
                        built.graph.shortestPath(
                            from: built.vertices[s],
                            until: { targets.contains($0) },
                            using: .aStar(weight: .nonnegative(built.weight), heuristic: .uniform(0))
                        )
                    ),
                ]
                for (using, path) in strategies {
                    let end = path.map { built.id($0.destination) }
                    let holds: Bool
                    if let nearest, let path, let end {
                        holds = built.walkProblem(path, from: s, to: end) == nil && matches.contains(end) && built.cost(path) == nearest
                    } else {
                        holds = nearest == nil && path == nil
                    }
                    verify(
                        holds,
                        else: Counterexample(
                            summary: "shortestPath(until:) does not end at a nearest match",
                            call: "graph.shortestPath(from: v[\(s)], until: \(condition), using: \(using))",
                            spec: spec,
                            expected: nearest.map { "a route of cost \($0) to one of \(matches.filter { distances[$0] == nearest })" } ?? "nil",
                            actual: path.map { "\(built.describe($0)), cost \(built.cost($0))" } ?? "nil",
                            assertion: nearest == nil ? "result == nil" : "result != nil"
                        )
                    )
                }
            }
        }

        @Test func dijkstraDistancesMatchReference() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex) { spec, pick in
                let s = pick % spec.vertexCount
                let built = Built(spec)
                let result = built.graph.shortestDistances(from: built.vertices[s], using: .dijkstra(weight: .nonnegative(built.weight)))
                let actual = built.vertices.map { result[$0] }
                let expected = spec.distances(from: s).map { $0.map(Double.init) }
                #expect(actual == expected)
            }
        }

        @Test func singleSourceStrategiesReturnShortestRoutes() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex) { spec, pick in
                let s = pick % spec.vertexCount
                let built = Built(spec)
                let source = built.vertices[s]
                let expected = spec.distances(from: s)
                let results = [
                    ("Bellman–Ford", built.graph.shortestPaths(from: source, using: .bellmanFord(weight: built.weight))),
                    ("SPFA", built.graph.shortestPaths(from: source, using: .spfa(weight: built.weight))),
                ]
                for (name, result) in results {
                    let distances = built.vertices.map { result.distance(to: $0)?.finiteValue }
                    let reference = expected.map { $0.map(Double.init) }
                    #expect(distances == reference, "\(name) distances")
                    #expect(!result.hasNegativeCycle, "\(name) negative cycle")
                    for v in spec.vertices {
                        let path = result.path(from: source, to: built.vertices[v], in: built.graph)
                        let reachable = expected[v] != nil
                        #expect((path != nil) == reachable, "\(name) path to \(v)")
                        if let path {
                            let problem = built.walkProblem(path, from: s, to: v)
                            #expect(problem == nil, "\(name) path to \(v)")
                            #expect(built.cost(path) == expected[v], "\(name) path cost to \(v)")
                        }
                    }
                }
            }
        }

        @Test func pointToPointStrategiesReturnShortestRoutes() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                checkPointToPoint(spec, from: s, to: t)
            }
        }

        @Test func sharedShortestPathRegressions() {
            for example in PathExample.regressions {
                checkPointToPoint(example.graph, from: example.source, to: example.target)
            }
        }

        private func checkPointToPoint(_ spec: GraphSpec, from s: Int, to t: Int) {
            let built = Built(spec)
            let source = built.vertices[s]
            let target = built.vertices[t]
            let expected = spec.distances(from: s)[t]
            let weight = built.weight
            func check<A: ShortestPathAlgorithm<AdjacencyList>>(_ name: String, _ strategy: A) {
                let plain = built.graph.shortestPath(from: source, to: target, using: strategy)
                let observed = built.graph.shortestPath(from: source, to: target, using: strategy.observing { _ in })
                for (mode, path) in [("plain", plain), ("observed", observed)] {
                    do {
                        try spec.validateShortestPath(path.map(built.route), from: s, to: t, optimum: expected.map(Double.init))
                        if s == t {
                            #expect(path?.vertices == [source] && path?.edges.isEmpty == true, "\(name) (\(mode))")
                        }
                    } catch {
                        Issue.record("\(name) (\(mode)) from \(s) to \(t) on \(spec.debugDescription): \(error)")
                    }
                }
            }

            check("Dijkstra", .dijkstra(weight: .nonnegative(weight)))
            check("A*", .aStar(weight: .nonnegative(weight), heuristic: .uniform(0)))
            check("IDA*", .idaStar(weight: .nonnegative(weight), heuristic: .uniform(0)))
            check("uniform-cost search", .uniformCostSearch(weight: .nonnegative(weight)))
            check("bidirectional Dijkstra", .bidirectionalDijkstra(weight: .nonnegative(weight)))
            check("Bellman–Ford", .bellmanFord(weight: weight))
            check("SPFA", .spfa(weight: weight))
            let bound = spec.arcs.map(\.weight).max() ?? 0
            check("Dial", .dial(maximumEdgeWeight: bound, weight: built.capacity))
            check("Floyd–Warshall", FloydWarshallAllPairs(weight: weight))
            check("Johnson", Johnson(weight: weight))
            check("contraction hierarchy", ContractionHierarchyAlgorithm(weight: .nonnegative(weight)))
            check("Yen", Yen(weight: .nonnegative(weight)))
            #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
                check(
                    "time-dependent Dijkstra",
                    .timeDependentDijkstra(departingAt: 0) { edge, time in
                        time + spec.arcs[built.id(edge)].weight
                    }
                )
            #endif
        }

        @Test func allPairsStrategiesMatchReference() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let expected = spec.vertices.map { spec.distances(from: $0).map { $0.map(Double.init) } }
                let floyd = built.graph.shortestPathsForAllPairs(using: .floydWarshall(weight: built.weight))
                let johnson = built.graph.shortestPathsForAllPairs(using: .johnson(weight: built.weight))
                for (name, result) in [("Floyd–Warshall", floyd), ("Johnson", johnson)] {
                    let actual = built.vertices.map { a in built.vertices.map { b in result.distance(from: a, to: b)?.finiteValue } }
                    #expect(actual == expected, "\(name) distances")
                    for a in spec.vertices {
                        for b in spec.vertices {
                            let path = result.path(from: built.vertices[a], to: built.vertices[b], in: built.graph)
                            #expect((path != nil) == (expected[a][b] != nil), "\(name) path \(a)→\(b) existence")
                            if let path {
                                let problem = built.walkProblem(path, from: a, to: b)
                                #expect(problem == nil, "\(name) path \(a)→\(b)")
                                #expect(Double(built.cost(path)) == expected[a][b], "\(name) path \(a)→\(b) cost")
                            }
                        }
                    }
                }
            }
        }

        @Test func contractionHierarchyMatchesReference() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.keys) { spec, keys in
                let rank = permutation(keys, count: spec.vertexCount)
                let built = Built(spec)
                let ids = built.vertexIDs
                let hierarchy = built.graph.contractionHierarchy(weight: .nonnegative(built.weight), vertexRank: { rank[ids[$0]!] })
                for a in spec.vertices {
                    let expected = spec.distances(from: a)
                    for b in spec.vertices {
                        let distance = hierarchy.shortestDistance(from: built.vertices[a], to: built.vertices[b])
                        #expect(distance == expected[b].map(Double.init), "distance \(a)→\(b)")
                        let path = hierarchy.shortestPath(from: built.vertices[a], to: built.vertices[b])
                        #expect((path != nil) == (expected[b] != nil), "path \(a)→\(b) existence")
                        if let path {
                            #expect(Set(path.vertices).count == path.vertices.count)
                            let problem = built.walkProblem(path, from: a, to: b)
                            #expect(problem == nil, "path \(a)→\(b)")
                            #expect(built.cost(path) == expected[b], "path \(a)→\(b) cost")
                        }
                    }
                }
            }
        }

        /// Check current snapshots and both older formats that could omit required shortcuts.
        @Test func contractionHierarchySurvivesAJSONRoundTrip() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.keys, Gen.int(in: 0 ... 2)) { spec, keys, legacy in
                let rank = permutation(keys, count: spec.vertexCount)
                let built = Built(spec)
                let ids = built.vertexIDs
                let hierarchy = built.graph.contractionHierarchy(weight: .nonnegative(built.weight), vertexRank: { rank[ids[$0]!] })
                guard var data = try? JSONEncoder().encode(hierarchy.snapshot()) else {
                    Issue.record("the snapshot does not encode")
                    return
                }
                if legacy != 0 {
                    guard var object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                        Issue.record("the snapshot is not a JSON object")
                        return
                    }
                    object["version"] = legacy == 1 ? nil : 2
                    let missingShortcuts: [Any] = []
                    object["shortcuts"] = missingShortcuts
                    guard let old = try? JSONSerialization.data(withJSONObject: object) else {
                        Issue.record("the legacy snapshot does not encode")
                        return
                    }
                    data = old
                }
                guard let snapshot = try? JSONDecoder().decode(ContractionHierarchySnapshot<Built.Vertex, Double>.self, from: data) else {
                    Issue.record("the snapshot does not decode")
                    return
                }
                let format = ["current", "unversioned", "version 2"][legacy]
                let restored = ContractionHierarchy.restore(from: snapshot, graph: built.graph, weight: .nonnegative(built.weight))
                var problems: [String] = []
                for a in spec.vertices {
                    let expected = spec.distances(from: a)
                    for b in spec.vertices {
                        let distance = restored.shortestDistance(from: built.vertices[a], to: built.vertices[b])
                        let path = restored.shortestPath(from: built.vertices[a], to: built.vertices[b])
                        if distance != expected[b].map(Double.init) {
                            problems.append("distance \(a)→\(b) is \(distance.map { "\(Int($0))" } ?? "nil"), not \(expected[b].map(String.init) ?? "nil")")
                        } else if (path != nil) != (expected[b] != nil) {
                            problems.append("path \(a)→\(b) is \(path == nil ? "missing" : "present")")
                        } else if let path,
                            let wrong = built.walkProblem(path, from: a, to: b) ?? (built.cost(path) == expected[b] ? nil : "costs \(built.cost(path))")
                        {
                            problems.append("path \(a)→\(b): \(wrong)")
                        }
                    }
                }
                verify(
                    problems.isEmpty,
                    else: Counterexample(
                        summary: "restoring a contraction hierarchy from JSON (\(format)) changed its answers",
                        call: "ContractionHierarchy.restore(from: decoded, graph: graph, weight: .property(\\.weight))",
                        spec: spec,
                        expected: "reference distances and routes for every pair, with contraction ranks \(rank)",
                        actual: problems.prefix(3).joined(separator: "; "),
                        assertion: "problems.isEmpty"
                    )
                )
            }
        }

        @Test func unweightedDistancesCountEdgesOnShortestRoutes() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex) { spec, pick in
                let s = pick % spec.vertexCount
                let built = Built(spec)
                let result = built.graph.unweightedDistances(from: built.vertices[s])
                let actual = built.vertices.map { result[$0] }
                #expect(actual == spec.hops(from: s))
            }
        }

        @Test func yenReturnsDistinctLooplessRoutesInCostOrder() async {
            let routeCount = Gen.int(in: 1 ... 5)
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, GraphGen.vertex, routeCount) { spec, a, b, k in
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                guard s != t else { return }
                let built = Built(spec)
                let paths = built.graph.kShortestPaths(from: built.vertices[s], to: built.vertices[t], k: k, using: .yen(weight: .nonnegative(built.weight)))
                let costs = paths.map(built.cost)
                let routes = paths.map { $0.edges.map(built.id) }
                let expected = spec.distances(from: s)[t]
                #expect(paths.count <= k)
                #expect(paths.isEmpty == (expected == nil), "routes exist exactly when the target is reachable")
                #expect(costs.first == expected, "the first route is a shortest route")
                #expect(costs == costs.sorted(), "routes in nondecreasing cost order")
                #expect(Set(routes).count == routes.count, "routes are distinct")
                for path in paths {
                    let problem = built.walkProblem(path, from: s, to: t)
                    #expect(problem == nil)
                    let vertexIDs = path.vertices.map(built.id)
                    #expect(Set(vertexIDs).count == vertexIDs.count, "route \(vertexIDs) repeats a vertex")
                }
            }
        }

        // MARK: Metamorphic relations

        /// Vertex insertion order and edge insertion order are storage details. Distances must not depend on them.
        @Test func distancesIgnoreInsertionOrder() async {
            let edgeShuffle = Gen.int(in: 0 ... 999).array(of: 14)
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, GraphGen.keys, edgeShuffle) { spec, pick, vertexKeys, edgeKeys in
                let s = pick % spec.vertexCount
                let edgeOrder = spec.arcs.indices.sorted { (edgeKeys[$0], $0) < (edgeKeys[$1], $1) }
                let built = Built(spec, insertion: permutation(vertexKeys, count: spec.vertexCount), edgeOrder: edgeOrder)
                let result = built.graph.shortestDistances(from: built.vertices[s], using: .dijkstra(weight: .nonnegative(built.weight)))
                let actual = built.vertices.map { result[$0] }
                let expected = spec.distances(from: s).map { $0.map(Double.init) }
                #expect(actual == expected)
            }
        }

        /// The distance from `s` to `v` equals the distance from `v` to `s` in the reversed view.
        @Test func reversedViewSwapsDistanceDirection() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex) { spec, pick in
                let s = pick % spec.vertexCount
                let built = Built(spec)
                let forward = built.graph.shortestDistances(from: built.vertices[s], using: .dijkstra(weight: .nonnegative(built.weight)))
                let view = built.graph.reversed()
                let backward = built.vertices.map { v in
                    view.shortestDistances(from: v, using: .dijkstra(weight: .nonnegative(view.costFromBase(built.weight))))[built.vertices[s]]
                }
                #expect(built.vertices.map { forward[$0] } == backward)
            }
        }

        /// Adding an edge can only shorten distances, and only to targets reachable through it.
        @Test func addingAnEdgeNeverLengthensDistances() async {
            let weight = Gen.int(in: 0 ... 9)
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, GraphGen.vertex, GraphGen.vertex, weight) { spec, pick, a, b, w in
                let s = pick % spec.vertexCount
                var extended = spec
                extended.arcs.append(Arc(source: a % spec.vertexCount, target: b % spec.vertexCount, weight: w))
                let before = Built(spec)
                let after = Built(extended)
                let old = before.graph.shortestDistances(from: before.vertices[s], using: .dijkstra(weight: .nonnegative(before.weight)))
                let new = after.graph.shortestDistances(from: after.vertices[s], using: .dijkstra(weight: .nonnegative(after.weight)))
                for v in spec.vertices {
                    let previous = old[before.vertices[v]] ?? .infinity
                    let current = new[after.vertices[v]] ?? .infinity
                    #expect(current <= previous, "distance to \(v) grew from \(previous) to \(current)")
                }
            }
        }
    }
#endif
