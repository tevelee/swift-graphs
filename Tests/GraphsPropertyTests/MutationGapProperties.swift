import Graphs
import PropertyBased
import Testing

// Properties for gaps that mutation testing exposed: mutants in these areas survived the unit
// tests, the other properties and Verification/. See PropertyTesting/README.md.

extension GraphSpec {
    /// The same edges in both directions, without loops or parallel edges.
    var symmetric: GraphSpec {
        var pairs = Set<[Int]>()
        for arc in arcs where arc.source != arc.target {
            pairs.insert([arc.source, arc.target])
            pairs.insert([arc.target, arc.source])
        }
        var result = self
        result.arcs = pairs.sorted { $0.lexicographicallyPrecedes($1) }.map { Arc(source: $0[0], target: $0[1], weight: 1) }
        return result
    }

    /// Whether some order of all vertices follows arcs, optionally returning to the first vertex.
    ///
    /// Held–Karp dynamic programming: `ends[set]` holds the vertices where a walk through exactly
    /// the vertices in `set` can end. A closed walk may start anywhere, so it starts at vertex 0.
    func hasHamiltonianWalk(closed: Bool) -> Bool {
        let n = vertexCount
        guard n > 0 else { return false }
        var successors = [Int](repeating: 0, count: n)
        for arc in arcs { successors[arc.source] |= 1 << arc.target }
        var ends = [Int](repeating: 0, count: 1 << n)
        for start in closed ? [0] : Array(vertices) { ends[1 << start] |= 1 << start }
        for set in 1 ..< (1 << n) where ends[set] != 0 {
            for v in vertices where ends[set] & (1 << v) != 0 {
                var next = successors[v] & ~set
                while next != 0 {
                    let w = next.trailingZeroBitCount
                    ends[set | (1 << w)] |= 1 << w
                    next &= next - 1
                }
            }
        }
        let last = ends[(1 << n) - 1]
        return closed ? vertices.contains { last & (1 << $0) != 0 && successors[$0] & 1 != 0 } : last != 0
    }

    /// Brandes' quantity by enumeration: for every ordered pair s ≠ t, the fraction of shortest
    /// routes (by hop count, counting parallel edges separately) that pass through each vertex.
    var betweenness: [Double] {
        let hopTable = vertices.map { hops(from: $0) }
        func routes(_ s: Int, _ t: Int) -> Double {
            guard let length = hopTable[s][t] else { return 0 }
            if length == 0 { return 1 }
            return arcs.filter { hopTable[s][$0.source] == length - 1 && $0.target == t }.reduce(0.0) { $0 + routes(s, $1.source) }
        }
        var result = [Double](repeating: 0, count: vertexCount)
        for s in vertices {
            for t in vertices where t != s {
                guard let length = hopTable[s][t] else { continue }
                let total = routes(s, t)
                for v in vertices where v != s && v != t {
                    guard let toV = hopTable[s][v], let fromV = hopTable[v][t], toV + fromV == length else { continue }
                    result[v] += routes(s, v) * routes(v, t) / total
                }
            }
        }
        return result
    }
}

private func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) <= 1e-9 * max(1, abs(a), abs(b)) }

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Suite(.replaySeed)
    struct TreeProperties {
        /// An undirected multigraph is a tree exactly when it is connected and has one edge fewer than vertices.
        @Test func treeStrategiesMatchConnectivityAndEdgeCount() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 8)) { spec in
                let undirected = Built(spec).graph.undirected()
                let expected = spec.weakComponents.count == 1 && spec.arcs.count == spec.vertexCount - 1
                #expect(undirected.isTree(using: .dfs()) == expected, "composite DFS")
                #expect(undirected.isTree(using: .bfs()) == expected, "composite BFS")
                #expect(undirected.isTree(using: .singlePass()) == expected, "single-pass DFS")
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    @Suite(.replaySeed)
    struct HamiltonianProperties {
        @Test func hamiltonianSearchesMatchExhaustiveSearch() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 12, loops: false, parallel: false)) { spec in
                let symmetric = spec.symmetric
                let graph = Built(symmetric).graph
                if spec.vertexCount >= 3 {
                    let cycle = graph.hamiltonianCycle(using: .backtracking()) != nil
                    #expect(cycle == symmetric.hasHamiltonianWalk(closed: true), "backtracking cycle")
                }
                let path = graph.hamiltonianPath(using: .backtracking()) != nil
                #expect(path == symmetric.hasHamiltonianWalk(closed: false), "backtracking path")
            }
        }

        /// The defaults try Dirac's and Ore's conditions before searching. On directed graphs dense
        /// enough for the conditions to hold, with loops and parallel arcs, they must agree with search.
        @Test func hamiltonianDefaultsMatchExhaustiveSearch() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 48)) { spec in
                let graph = Built(spec).graph
                if spec.vertexCount >= 3 {
                    #expect(graph.hasHamiltonianCycle() == spec.hasHamiltonianWalk(closed: true), "hasHamiltonianCycle()")
                }
                #expect(graph.hasHamiltonianPath() == spec.hasHamiltonianWalk(closed: false), "hasHamiltonianPath()")
            }
        }

        /// Found by comparing the defaults with exhaustive search. Dirac's and Ore's checks used to
        /// read `degree(of:)`, which adds in- and out-degree, so an undirected graph stored in both
        /// directions passed them with every degree doubled, and the search never ran.
        @Test func degreeShortcutsDoNotReportMissingHamiltonianWalks() {
            func symmetric(_ count: Int, _ pairs: [(Int, Int)]) -> AdjacencyList {
                var graph = AdjacencyList()
                let vertices = (0 ..< count).map { _ in graph.addVertex() }
                for (u, v) in pairs {
                    _ = graph.addEdge(from: vertices[u], to: vertices[v])
                    _ = graph.addEdge(from: vertices[v], to: vertices[u])
                }
                return graph
            }
            let path = symmetric(3, [(1, 0), (0, 2)])
            #expect(path.hamiltonianCycle(using: .backtracking()) == nil)
            #expect(!path.hasHamiltonianCycle(), "1–0–2 has no cycle through all three vertices")
            let triangleAndIsolate = symmetric(4, [(1, 0), (2, 0), (2, 1)])
            #expect(triangleAndIsolate.hamiltonianPath(using: .backtracking()) == nil)
            #expect(!triangleAndIsolate.hasHamiltonianPath(), "vertex 3 has no edges")
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    @Suite(.replaySeed)
    struct CentralityProperties {
        @Test func betweennessMatchesEnumeratedShortestRoutes() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(loops: false)) { spec in
                let built = Built(spec)
                let expected = spec.betweenness
                let raw = built.graph.centrality(using: .betweenness(normalized: false))
                let normalized = built.graph.centrality(using: .betweenness(normalized: true))
                let n = Double(spec.vertexCount)
                let scale = n > 2 ? 1 / ((n - 1) * (n - 2)) : 0
                for v in spec.vertices {
                    let rawValue = raw.values[built.vertices[v]] ?? .nan
                    let normalizedValue = normalized.values[built.vertices[v]] ?? .nan
                    #expect(close(rawValue, expected[v]), "raw betweenness of \(v): \(rawValue) ≠ \(expected[v])")
                    #expect(close(normalizedValue, expected[v] * scale), "normalized betweenness of \(v): \(normalizedValue)")
                }
            }
        }

        /// For a graph stored in both directions, `isDirected: false` counts each unordered pair once:
        /// half the ordered-pair sum, normalized by the (n−1)(n−2)/2 pairs that exclude the vertex.
        @Test func undirectedBetweennessCountsEachPairOnce() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(loops: false)) { spec in
                let symmetric = spec.symmetric
                let built = Built(symmetric)
                let expected = symmetric.betweenness.map { $0 / 2 }
                let raw = built.graph.centrality(using: BetweennessCentralityAlgorithm(normalized: false, isDirected: false))
                let normalized = built.graph.centrality(using: BetweennessCentralityAlgorithm(normalized: true, isDirected: false))
                let n = Double(spec.vertexCount)
                let scale = n > 2 ? 2 / ((n - 1) * (n - 2)) : 0
                for v in spec.vertices {
                    let rawValue = raw.values[built.vertices[v]] ?? .nan
                    let normalizedValue = normalized.values[built.vertices[v]] ?? .nan
                    #expect(close(rawValue, expected[v]), "raw undirected betweenness of \(v): \(rawValue) ≠ \(expected[v])")
                    #expect(close(normalizedValue, expected[v] * scale), "normalized undirected betweenness of \(v): \(normalizedValue)")
                    #expect(normalizedValue <= 1 + 1e-9, "normalized undirected betweenness of \(v) exceeds 1: \(normalizedValue)")
                }
            }
        }

        /// Power iteration rescales by the largest value every round, so values stay in [0, 1].
        @Test func eigenvectorCentralityIsScaledToTheLargestValue() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let values = built.vertices.map { built.graph.centrality(using: .eigenvector()).values[$0] ?? .nan }
                let largest = values.max() ?? 0
                let nonNegative = values.allSatisfy { $0 >= 0 }
                #expect(nonNegative, "negative eigenvector centrality \(values)")
                #expect(close(largest, 0) || close(largest, 1), "largest eigenvector centrality \(largest)")
            }
        }
    }

    /// The documentation promises normalized values in [0, 1]. For an undirected graph stored as both
    /// directions, every unordered pair used to count twice, and dividing by (n−1)(n−2)/2 doubled the result.
    @Test func undirectedBetweennessNormalizationStaysWithinOne() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        for (u, v) in [(a, b), (b, a), (b, c), (c, b)] { _ = graph.addEdge(from: u, to: v) }
        let result = graph.centrality(using: BetweennessCentralityAlgorithm(normalized: true, isDirected: false))
        let center = result.values[b] ?? .nan
        #expect(close(center, 1), "the center of a three-vertex path lies on every route: \(center)")
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Suite(.replaySeed)
    struct ObservationProperties {
        /// Dijkstra settles each vertex once, in order of distance, and reports every outgoing edge of it.
        @Test func dijkstraEventsFollowTheSettlingOrder() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                let built = Built(spec)
                let distances = spec.distances(from: s)
                var examined: [Int] = []
                var finished: [Int] = []
                var edges: [Int] = []
                var judged = 0
                let algorithm = DijkstraShortestPathAlgorithm(weight: .nonnegative(built.weight)).observing { event in
                    switch event {
                        case .vertexExamined(let vertex): examined.append(built.vertexIDs[vertex]!)
                        case .vertexFinished(let vertex): finished.append(built.vertexIDs[vertex]!)
                        case .edgeExamined(let edge): edges.append(built.edgeIDs[edge]!)
                        case .edgeRelaxed, .edgeNotRelaxed: judged += 1
                    }
                }
                let path = built.graph.shortestPath(from: built.vertices[s], to: built.vertices[t], using: algorithm)
                #expect((path != nil) == (distances[t] != nil))
                let distinct = Set(examined).count == examined.count
                #expect(distinct, "a vertex was examined twice: \(examined)")
                #expect(finished == examined, "finished \(finished) ≠ examined \(examined)")
                let ordered = zip(examined, examined.dropFirst()).allSatisfy { (distances[$0] ?? .max) <= (distances[$1] ?? .max) }
                #expect(ordered, "examined out of distance order: \(examined)")
                let reported = multiset(edges)
                let expectedEdges = multiset(spec.arcs.indices.filter { examined.contains(spec.arcs[$0].source) })
                let allEdges = reported == expectedEdges || examined.last == t
                #expect(allEdges, "examined edges \(edges.sorted()) ≠ outgoing edges of examined vertices")
                #expect(judged == edges.count, "\(judged) relaxation outcomes for \(edges.count) examined edges")
            }
        }

        /// A full single-source run settles every reachable vertex once and judges each of its outgoing edges once.
        @Test func dijkstraDistanceEventsCoverTheReachablePart() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex) { spec, a in
                let s = a % spec.vertexCount
                let built = Built(spec)
                let distances = spec.distances(from: s)
                var examined: [Int] = []
                var finished: [Int] = []
                var edges: [Int] = []
                var relaxed: [Int] = []
                var notRelaxed: [Int] = []
                let algorithm = DijkstraShortestPathAlgorithm(weight: .nonnegative(built.weight)).observing { event in
                    switch event {
                        case .vertexExamined(let vertex): examined.append(built.vertexIDs[vertex]!)
                        case .vertexFinished(let vertex): finished.append(built.vertexIDs[vertex]!)
                        case .edgeExamined(let edge): edges.append(built.edgeIDs[edge]!)
                        case .edgeRelaxed(let relaxation): relaxed.append(built.edgeIDs[relaxation.edge]!)
                        case .edgeNotRelaxed(let edge): notRelaxed.append(built.edgeIDs[edge]!)
                    }
                }
                let result = built.graph.shortestDistances(from: built.vertices[s], using: algorithm)
                let reachable = spec.vertices.filter { distances[$0] != nil }
                for v in spec.vertices {
                    #expect(result[built.vertices[v]] == distances[v].map(Double.init), "distance to \(v)")
                }
                #expect(examined.sorted() == reachable, "examined \(examined) ≠ reachable \(reachable)")
                #expect(finished == examined, "finished \(finished) ≠ examined \(examined)")
                let ordered = zip(examined, examined.dropFirst()).allSatisfy { distances[$0]! <= distances[$1]! }
                #expect(ordered, "examined out of distance order: \(examined)")
                let outgoing = spec.arcs.indices.filter { distances[spec.arcs[$0].source] != nil }
                #expect(edges.sorted() == outgoing, "examined edges \(edges.sorted()) ≠ \(outgoing)")
                #expect((relaxed + notRelaxed).sorted() == outgoing, "judged edges \((relaxed + notRelaxed).sorted()) ≠ \(outgoing)")
                let improving = relaxed.allSatisfy { id in
                    let arc = spec.arcs[id]
                    return distances[arc.source]! + arc.weight >= distances[arc.target]!
                }
                #expect(improving, "a relaxed edge would beat the shortest distance")
            }
        }
    }
#endif
