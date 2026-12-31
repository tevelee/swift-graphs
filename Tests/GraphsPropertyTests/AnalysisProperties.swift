import Graphs
import PropertyBased
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Coloring and centrality results checked against their defining conditions.
    @Suite(.replaySeed)
    struct AnalysisProperties {

        /// There are 16^257 shortest paths from start to finish, more than Int or Double can hold.
        /// Every route between two vertices still passes through every intermediate vertex.
        @Test func betweennessWithExponentiallyManyShortestPaths() {
            var graph = AdjacencyList()
            let vertices = (0 ... 257).map { _ in graph.addVertex() }
            for (a, b) in zip(vertices, vertices.dropFirst()) {
                for _ in 0 ..< 16 { _ = graph.addEdge(from: a, to: b) }
            }
            let result = graph.centrality(using: .betweenness(normalized: false))
            for (index, vertex) in vertices.enumerated() {
                let pairs = index * (vertices.count - index - 1)
                #expect(result.centrality(for: vertex) == Double(pairs))
            }
        }

        @Test func betweennessSplitsTiesAcrossTheDoubleOverflowBoundary() {
            var graph = AdjacencyList()
            let prefix = (0 ... 255).map { _ in graph.addVertex() }
            for (a, b) in zip(prefix, prefix.dropFirst()) {
                for _ in 0 ..< 16 { graph.addEdge(from: a, to: b) }
            }
            // From the first source, one branch has 2^1020 shortest paths
            // and the other has 31 times as many, beyond finite Double.
            let left = graph.addVertex()
            let right = graph.addVertex()
            let end = graph.addVertex()
            graph.addEdge(from: prefix[255], to: left)
            for _ in 0 ..< 31 { graph.addEdge(from: prefix[255], to: right) }
            graph.addEdge(from: left, to: end)
            graph.addEdge(from: right, to: end)

            // Each of the 256 sources contributes 1/32 and 31/32 to the two branches.
            let scores = graph.centrality(using: .betweenness(normalized: false))
            let saved = graph.centrality(using: .betweenness(using: .bfs().recordingAllPredecessors(), normalized: false))
            for result in [scores, saved] {
                #expect(result.centrality(for: left) == 8)
                #expect(result.centrality(for: right) == 248)
            }
        }

        @Test func coloringStrategiesProduceProperColorings() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(loops: false)) { spec in
                let built = Built(spec)
                let colorings = [
                    ("greedy", built.graph.coloring(using: .greedy())),
                    ("DSatur", built.graph.coloring(using: .dsatur())),
                    ("Welsh–Powell", built.graph.coloring(using: .welshPowell())),
                ]
                for (name, coloring) in colorings {
                    let colors = built.vertices.map(coloring.color(for:))
                    #expect(!colors.contains(nil), "\(name) colors every vertex")
                    let conflicts = spec.arcs.filter { colors[$0.source] == colors[$0.target] }
                    #expect(conflicts.isEmpty, "\(name) gives these edges same-colored endpoints: \(conflicts)")
                    #expect(coloring.isProper, "\(name) reports a proper coloring")
                    #expect(coloring.colorCount == Set(colors).count, "\(name) color count")
                }
            }
        }

        /// Recompute every candidate's saturation from the input arcs at each step.
        @Test func dsaturBreaksTiesByDistinctDegreeThenVertexOrder() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let neighbors = spec.vertices.map { vertex in
                    Set(
                        spec.arcs.compactMap { arc in
                            arc.source == vertex ? arc.target : arc.target == vertex ? arc.source : nil
                        }
                    )
                }
                var colors = [Int?](repeating: nil, count: spec.vertexCount)
                var expected: [Int] = []
                for _ in spec.vertices {
                    let taken = neighbors.map { Set($0.compactMap { colors[$0] }) }
                    func priority(_ vertex: Int) -> (Int, Int, Int) {
                        (taken[vertex].count, neighbors[vertex].count, -vertex)
                    }
                    guard let next = spec.vertices.filter({ colors[$0] == nil }).max(by: { priority($0) < priority($1) }) else { break }
                    expected.append(next)
                    colors[next] = (0...).first { !taken[next].contains($0) }
                }

                typealias Strategy = DSatur<AdjacencyList, Int>
                var actual: [Int] = []
                let strategy = Strategy().observing(Strategy.EventCases.colorAssigned) { actual.append(built.id($0.vertex)) }
                let result = built.graph.coloring(using: strategy)
                #expect(actual == expected)
                #expect(built.vertices.map(result.color(for:)) == colors)
                #expect(result.isProper == !spec.arcs.contains { $0.source == $0.target })
            }
        }

        /// Sequential coloring takes the vertices in the order its ordering algorithm returns, whichever algorithm
        /// that is, and gives each the smallest color no colored neighbor holds, across edges in either direction.
        @Test func sequentialColoringIsFirstFitAlongItsOrdering() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(loops: false), Gen.int(in: 0 ... 3)) { spec, kind in
                let built = Built(spec)
                let name: String
                let order: [Built.Vertex]
                let coloring: GraphColoring<Built.Vertex, Int>
                switch kind {
                    case 0:
                        name = ".smallestLastVertex()"
                        order = SmallestLastVertexOrdering<AdjacencyList>().vertexOrder(in: built.graph)
                        coloring = built.graph.coloring(using: .sequential(orderUsing: .smallestLastVertex()))
                    case 1:
                        name = ".reverseCuthillMcKee()"
                        order = ReverseCuthillMcKee<AdjacencyList>().vertexOrder(in: built.graph)
                        coloring = built.graph.coloring(using: .sequential(orderUsing: .reverseCuthillMcKee()))
                    case 2:
                        name = ".smallestLastVertex().observing { _ in }"
                        order = SmallestLastVertexOrdering<AdjacencyList>().vertexOrder(in: built.graph)
                        coloring = built.graph.coloring(using: .sequential(orderUsing: .smallestLastVertex().observing { _ in }))
                    default:
                        name = "ReversedOrdering()"
                        order = built.graph.vertices().reversed()
                        coloring = built.graph.coloring(using: .sequential(orderUsing: ReversedOrdering()))
                }
                let list = { (colors: [Int?]) in "[" + colors.map { $0.map(String.init) ?? "nil" }.joined(separator: ", ") + "]" }
                var expected = [Int?](repeating: nil, count: spec.vertexCount)
                for vertex in order.map(built.id) {
                    let taken = Set(spec.arcs.compactMap { $0.source == vertex ? expected[$0.target] : $0.target == vertex ? expected[$0.source] : nil })
                    expected[vertex] = (0...).first { !taken.contains($0) }
                }
                let actual = built.vertices.map(coloring.color(for:))
                let conflicts = spec.arcs.filter { actual[$0.source] == actual[$0.target] }
                verify(
                    actual == expected && conflicts.isEmpty && coloring.isProper,
                    else: Counterexample(
                        summary: "sequential coloring with \(name) is not first-fit along that ordering"
                            + (conflicts.isEmpty ? "" : "; same-colored ends on \(conflicts.map { "\($0.source)→\($0.target)" })"),
                        call: "graph.coloring(using: .sequential(orderUsing: \(name)))",
                        spec: spec,
                        expected: "colors by vertex \(list(expected)), along order \(order.map(built.id))",
                        actual: "colors by vertex \(list(actual)), isProper \(coloring.isProper)",
                        assertion: "v.map(result.color(for:)) == \(list(expected))",
                        steps: kind == 3
                            ? [
                                "struct ReversedOrdering: VertexOrderingAlgorithm {",
                                "    enum Event {}",
                                "    func vertexOrder(",
                                "        in graph: AdjacencyList,",
                                "        observation: AlgorithmObservation<Event>?",
                                "    ) -> [AdjacencyList.VertexDescriptor] {",
                                "        graph.vertices().reversed()",
                                "    }",
                                "}",
                            ] : []
                    )
                )
            }
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            @Test func weightedBetweennessMatchesCheapestRoutes() async {
                await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 12, weights: 0 ... 5, loops: false)) { spec in
                    let built = Built(spec)
                    let scores = built.graph.centrality(
                        using: .betweenness(using: .dijkstra(weight: .nonnegative(built.weight)).recordingAllPredecessors()).unnormalized()
                    )
                    let stream = SinglePassGraph(spec)
                    let weight = CostDefinition<SinglePassGraph, Nonnegative<Int>>.edge { Nonnegative(spec.arcs[$0].weight) }
                    let streamed = stream.centrality(using: .betweenness(using: .dijkstra(weight: weight).recordingAllPredecessors()).unnormalized())
                    #expect(!stream.reopened)
                    // From the tail of a zero-cost arc its head has the same distance as the source.
                    if spec.arcs.contains(where: { $0.weight == 0 }) {
                        #expect(scores.values.isEmpty)
                        #expect(streamed.values.isEmpty)
                        return
                    }

                    var expected = [Double](repeating: 0, count: spec.vertexCount)
                    for source in spec.vertices {
                        for target in spec.vertices where source != target {
                            let routes = spec.looplessRoutes(from: source, to: target)
                            let costs = routes.map { route in route.reduce(0) { $0 + spec.arcs[$1].weight } }
                            guard let best = costs.min() else { continue }
                            let cheapest = routes.indices.filter { costs[$0] == best }
                            for index in cheapest {
                                for edge in routes[index].dropLast() {
                                    expected[spec.arcs[edge].target] += 1 / Double(cheapest.count)
                                }
                            }
                        }
                    }
                    for vertex in spec.vertices {
                        let score = scores.values[built.vertices[vertex]] ?? .nan
                        #expect(abs(score - expected[vertex]) < 1e-9)
                        #expect(abs((streamed.values[vertex] ?? .nan) - expected[vertex]) < 1e-9)
                    }
                }
            }
        #endif

        @Test func degreeCentralityCountsOutgoingEdges() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let result = built.graph.centrality(using: .degree(normalized: false))
                let actual = built.vertices.map { result.values[$0] }
                let expected = spec.vertices.map { v in Double(spec.arcs.filter { $0.source == v }.count) }
                #expect(actual == expected)
            }
        }

        /// Closeness is `(n - 1)` over the sum of edge counts on shortest routes to every other vertex, and 0
        /// for a vertex that reaches not every other vertex or for a graph of one vertex, as documented.
        @Test func closenessCentralityMatchesItsDefinition() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let result = built.graph.centrality(using: .closeness())
                let actual = built.vertices.map { result.values[$0] }
                let expected: [Double?] = spec.vertices.map { v in
                    let hops = spec.hops(from: v)
                    guard spec.vertexCount > 1, hops.allSatisfy({ $0 != nil }) else { return 0 }
                    return Double(spec.vertexCount - 1) / Double(hops.compactMap { $0 }.reduce(0, +))
                }
                let matches = zip(actual, expected).allSatisfy { a, e in a.map { abs($0 - e!) < 1e-12 } ?? false }
                verify(
                    matches,
                    else: Counterexample(
                        summary: "closeness centrality differs from (n - 1) / sum of distances",
                        call: "graph.centrality(using: .closeness()).values",
                        spec: spec,
                        expected: "\(expected.map { $0! })",
                        actual: "\(actual)"
                    )
                )
            }
        }

        /// Personalized PageRank returns the fixed point of its documented model: each vertex passes its score
        /// in equal shares along its outgoing edges, damped, and random jumps and dead ends follow the
        /// personalization. Weights that are all zero, negative or not finite throw.
        @Test func personalizedPageRankIsAFixedPointOfItsModel() async {
            let weights = Gen.int(in: -1 ... 4).array(of: GraphGen.maximumVertices)
            await propertyCheck(count: iterations, input: GraphGen.graph(), weights) { spec, raw in
                let built = Built(spec)
                let given = raw.prefix(spec.vertexCount).map { $0 < 0 ? (spec.vertexCount % 2 == 0 ? -1 : .nan) : Double($0) }
                var map = DictionaryPropertyMap<Built.Vertex, Double>(defaultValue: 0)
                for (v, w) in zip(built.vertices, given) { map[v] = w }
                let valid = given.allSatisfy { $0.isFinite && $0 >= 0 } && given.contains { $0 > 0 }
                let call = "try graph.centrality(using: .pageRank(personalization: weights, maxIterations: 5000, tolerance: 1e-14)).values"
                let algorithm = PersonalizedPageRank<AdjacencyList, DictionaryPropertyMap<Built.Vertex, Double>>.pageRank(
                    personalization: map,
                    maxIterations: 5000,
                    tolerance: 1e-14
                )
                guard let result = try? built.graph.centrality(using: algorithm) else {
                    verify(
                        !valid,
                        else: Counterexample(
                            summary: "personalized PageRank threw on valid weights \(given)",
                            call: call,
                            spec: spec,
                            expected: "scores",
                            actual: "an error"
                        )
                    )
                    return
                }
                guard valid else {
                    verify(
                        false,
                        else: Counterexample(
                            summary: "personalized PageRank accepted weights \(given)",
                            call: call,
                            spec: spec,
                            expected: "invalidPersonalization",
                            actual: "scores"
                        )
                    )
                    return
                }
                let r = built.vertices.map { result.values[$0] ?? .nan }
                let total = given.reduce(0, +)
                let p = given.map { $0 / total }
                let out = spec.vertices.map { v in spec.arcs.filter { $0.source == v }.count }
                let dangling = spec.vertices.filter { out[$0] == 0 }.reduce(0) { $0 + r[$1] }
                let next = spec.vertices.map { v in
                    0.85 * spec.arcs.filter { $0.target == v }.reduce(0) { $0 + r[$1.source] / Double(out[$1.source]) } + (1 - 0.85 + 0.85 * dangling) * p[v]
                }
                let residual = zip(r, next).map { abs($0 - $1) }.max() ?? 0
                let sum = r.reduce(0, +)
                verify(
                    residual < 1e-9 && abs(sum - 1) < 1e-9 && r.allSatisfy { $0 >= 0 },
                    else: Counterexample(
                        summary: "personalized PageRank is not a fixed point of its model (residual \(residual), sum \(sum))",
                        call: call,
                        spec: spec,
                        expected: "scores \(next) for personalization \(p)",
                        actual: "scores \(r)"
                    )
                )
            }
        }

        @Test func pageRankIsAProbabilityDistribution() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let result = built.graph.centrality(using: .pageRank(maxIterations: 500, tolerance: 1e-12))
                let scores = built.vertices.compactMap { result.values[$0] }
                let total = scores.reduce(0, +)
                #expect(scores.count == spec.vertexCount, "every vertex has a score")
                #expect(scores.allSatisfy { $0 >= 0 }, "scores \(scores)")
                #expect(abs(total - 1) < 1e-6, "scores sum to \(total)")
            }
        }
    }

    /// An ordering no built-in strategy provides: the vertex list reversed.
    struct ReversedOrdering: VertexOrderingAlgorithm {
        enum Event {}
        func vertexOrder(in graph: AdjacencyList, observation: AlgorithmObservation<Event>?) -> [AdjacencyList.VertexDescriptor] {
            graph.vertices().reversed()
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
    @Suite(.replaySeed)
    struct TourProperties {
        /// The heuristic strategies promise a Hamiltonian path or cycle whenever one exists, like backtracking:
        /// only their order of exploration differs. Every entry point must agree with enumeration, and each
        /// result must visit every vertex once along existing edges.
        @Test func heuristicHamiltonianSearchesFindAWalkWhenOneExists() async {
            let strategies = Gen.int(in: 0 ... 2)
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 12), strategies, GraphGen.vertex, GraphGen.vertex) { spec, kind, a, b in
                let n = spec.vertexCount
                let s = a % n
                let t = b % n
                let built = Built(spec)
                let (name, heuristic): (String, HeuristicHamiltonianPath<AdjacencyList>.Heuristic) =
                    [(".degreeBased", .degreeBased), (".random", .random), (".nearestNeighbor", .nearestNeighbor)][kind]
                let ends = spec.vertices.map { spec.hamiltonianEnds(from: $0) }
                let cycleExists = spec.arcs.contains { $0.target == 0 && ends[0] >> $0.source & 1 == 1 }
                let queries = [
                    HamiltonianQuery(
                        call: "graph.hamiltonian.path(using: .heuristic(\(name)))",
                        exists: ends.contains { $0 != 0 },
                        path: built.graph.hamiltonian.path(using: .heuristic(heuristic))
                    ),
                    HamiltonianQuery(
                        call: "graph.hamiltonian.path(from: v[\(s)], using: .heuristic(\(name)))",
                        exists: ends[s] != 0,
                        from: s,
                        path: built.graph.hamiltonian.path(from: built.vertices[s], using: .heuristic(heuristic))
                    ),
                    HamiltonianQuery(
                        call: "graph.hamiltonian.path(from: v[\(s)], to: v[\(t)], using: .heuristic(\(name)))",
                        exists: ends[s] >> t & 1 == 1,
                        from: s,
                        to: t,
                        path: built.graph.hamiltonian.path(from: built.vertices[s], to: built.vertices[t], using: .heuristic(heuristic))
                    ),
                    HamiltonianQuery(
                        call: "graph.hamiltonian.cycle(using: .heuristic(\(name)))",
                        exists: cycleExists,
                        closed: true,
                        path: built.graph.hamiltonian.cycle(using: .heuristic(heuristic))
                    ),
                ]
                for query in queries {
                    let (call, exists, closed, from, to, path) = (query.call, query.exists, query.closed, query.from, query.to, query.path)
                    var problem: String?
                    if let path {
                        let walk = path.vertices.map(built.id)
                        let visits = closed ? Array(walk.dropLast()) : walk
                        if let wrong = built.walkProblem(path, from: walk.first ?? -1, to: walk.last ?? -1) {
                            problem = wrong
                        } else if visits.sorted() != Array(spec.vertices) {
                            problem = "visits \(walk), not every vertex once"
                        } else if closed && walk.first != walk.last {
                            problem = "\(walk) does not return to its start"
                        } else if let from, walk.first != from {
                            problem = "\(walk) does not start at v[\(from)]"
                        } else if let to, walk.last != to {
                            problem = "\(walk) does not end at v[\(to)]"
                        }
                    }
                    verify(
                        (path != nil) == exists && problem == nil,
                        else: Counterexample(
                            summary: "heuristic Hamiltonian search \(exists ? "misses an existing" : "returns a") \(closed ? "cycle" : "path")",
                            call: call,
                            spec: spec,
                            expected: exists ? "a Hamiltonian \(closed ? "cycle" : "path")" : "nil",
                            actual: path.map { "\(built.describe($0))" + (problem.map { "; \($0)" } ?? "") } ?? "nil",
                            assertion: exists ? "result != nil" : "result == nil"
                        )
                    )
                }
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    @Suite(.replaySeed)
    struct IsomorphismMappingProperties {
        /// Renaming vertices yields an isomorphic graph. Each strategy must find a bijection that preserves every arc and its multiplicity.
        @Test func isomorphismFindsAMappingForAnyRelabeling() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.keys) { spec, keys in
                let renamed = spec.relabeled(permutation(keys, count: spec.vertexCount))
                let a = Built(spec)
                let b = Built(renamed)
                let mappings = [
                    ("VF2", a.graph.findIsomorphism(to: b.graph, using: .vf2())),
                    ("Weisfeiler–Lehman", a.graph.findIsomorphism(to: b.graph, using: .weisfeilerLehman())),
                    ("enhanced Weisfeiler–Lehman", a.graph.findIsomorphism(to: b.graph, using: .enhancedWeisfeilerLehman())),
                ]
                for (name, mapping) in mappings {
                    #expect(mapping != nil, "\(name) finds a mapping")
                    guard let mapping else { continue }
                    let image = a.vertices.map { mapping[$0].map(b.id) ?? -1 }
                    #expect(image.sorted() == Array(spec.vertices), "\(name) mapping \(image) is a bijection")
                    if image.sorted() == Array(spec.vertices) {
                        #expect(spec.arcCodes(under: image) == renamed.arcCodes(), "\(name) mapping \(image) preserves arcs")
                    }
                }
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
    @Suite(.replaySeed)
    struct CliqueProperties {
        @Test func bronKerboschListsEveryMaximalClique() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let cliques = undirected.cliques().cliques.map { Set($0.map(built.id)) }
                #expect(cliques.count == Set(cliques).count, "no clique is listed twice")
                #expect(Set(cliques) == spec.maximalCliques)
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
    @Suite(.replaySeed)
    struct EulerianProperties {
        /// A trail through every edge exists exactly when the edges are connected and the degree balance allows it.
        @Test func eulerianTrailsExistExactlyWhenDegreesBalance() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 9)) { spec in
                let built = Built(spec)
                let active = spec.vertices.filter { !spec.neighbors($0).isEmpty }
                let delta = active.map { v in spec.arcs.filter { $0.source == v }.count - spec.arcs.filter { $0.target == v }.count }
                let connected = active.first.map { first in spec.weakComponents.first { $0.contains(first) }!.isSuperset(of: active) } ?? true
                for closed in [false, true] {
                    let exists = connected && (delta.allSatisfy { $0 == 0 } || (!closed && delta.filter { $0 != 0 }.sorted() == [-1, 1]))
                    let path = closed ? built.graph.eulerian.cycle() : built.graph.eulerian.path()
                    let name = closed ? "cycle" : "path"
                    #expect((path != nil) == exists, "Eulerian \(name) existence")
                    if let path {
                        let s = built.id(path.source)
                        let t = built.id(path.destination)
                        let problem = built.walkProblem(path, from: s, to: t)
                        #expect(problem == nil, "Eulerian \(name)")
                        #expect(path.edges.map(built.id).sorted() == Array(spec.arcs.indices), "Eulerian \(name) uses each edge once")
                        #expect(!closed || s == t, "Eulerian cycle is closed")
                    }
                }
            }
        }
    }
#endif

extension GraphSpec {
    /// The vertices at which a walk from `start` that visits every vertex exactly once can end, as a bit mask.
    func hamiltonianEnds(from start: Int) -> Int {
        var successors = [Int](repeating: 0, count: vertexCount)
        for arc in arcs { successors[arc.source] |= 1 << arc.target }
        var ends = [Int](repeating: 0, count: 1 << vertexCount)
        ends[1 << start] = 1 << start
        for set in 1 ..< (1 << vertexCount) where ends[set] != 0 {
            for v in vertices where ends[set] >> v & 1 == 1 {
                var next = successors[v] & ~set
                while next != 0 {
                    let w = next.trailingZeroBitCount
                    ends[set | 1 << w] |= 1 << w
                    next &= next - 1
                }
            }
        }
        return ends[(1 << vertexCount) - 1]
    }
}

/// One Hamiltonian query, what enumeration says about it, and the library's answer.
struct HamiltonianQuery {
    var call: String
    var exists: Bool
    var closed = false
    var from: Int?
    var to: Int?
    var path: GraphPath<AdjacencyList.VertexDescriptor, AdjacencyList.EdgeDescriptor>?
}
