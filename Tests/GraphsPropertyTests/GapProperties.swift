import Graphs
import PropertyBased
import Testing

// Properties for areas that the first 25 properties did not reach.
// They were written after replaying historical fixes against that suite; see PropertyTesting/README.md.

/// Weights shifted by vertex potentials: `w(u, v) + p(v) − p(u)`.
///
/// Every cycle keeps its original non-negative weight, so the graph has negative edges
/// but no negative cycle, and shortest routes are the same as before the shift.
private func shifted(_ spec: GraphSpec, potentials: [Int]) -> GraphSpec {
    var result = spec
    result.arcs = spec.arcs.map { Arc(source: $0.source, target: $0.target, weight: $0.weight + potentials[$0.target] - potentials[$0.source]) }
    return result
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    private enum Position: VertexProperty { static let defaultValue = SIMD2<Double>.zero }

    @Suite(.replaySeed)
    struct InformedAndSignedPathProperties {

        /// Admissible heuristics never overestimate the remaining distance. They need not be consistent,
        /// so A* must reopen a vertex when it later finds a cheaper route to it.
        @Test func aStarWithAdmissibleHeuristicsReturnsShortestRoutes() async {
            let fractions = Gen.int(in: 0 ... 4).array(of: GraphGen.maximumVertices)
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, GraphGen.vertex, fractions) { spec, a, b, fractions in
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                let toTarget = spec.vertices.map { spec.distances(from: $0)[t] }
                let estimates = spec.vertices.map { v in Double((toTarget[v] ?? 0) * fractions[v] / 4) }
                let built = Built(spec)
                let ids = built.vertexIDs
                let heuristic = Heuristic<AdjacencyList, Double> { vertex, _ in estimates[ids[vertex]!] }
                let path = built.graph.shortestPath(
                    from: built.vertices[s],
                    to: built.vertices[t],
                    using: .aStar(weight: .nonnegative(built.weight), heuristic: heuristic)
                )
                let expected = spec.distances(from: s)[t]
                #expect((path != nil) == (expected != nil), "existence")
                if let path {
                    let problem = built.walkProblem(path, from: s, to: t)
                    #expect(problem == nil)
                    #expect(built.cost(path) == expected, "estimates \(estimates)")
                }
            }
        }

        /// No road is shorter than the city blocks it covers, so neither distance overestimates what remains.
        @Test func aStarWithCoordinateHeuristicsReturnsShortestRoutes() async {
            let coordinates = Gen.int(in: 0 ... 48).array(of: GraphGen.maximumVertices)
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, GraphGen.vertex, coordinates) { base, a, b, picks in
                let positions = picks.map { SIMD2(Double($0 % 7), Double($0 / 7)) }
                var spec = base
                spec.arcs = base.arcs.map { arc in
                    let blocks = positions[arc.source] - positions[arc.target]
                    return Arc(source: arc.source, target: arc.target, weight: arc.weight + Int(abs(blocks.x) + abs(blocks.y)))
                }
                let built = Built(spec)
                var graph = built.graph
                for v in spec.vertices { graph[built.vertices[v]][Position.self] = positions[v] }
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                let goal = built.vertices[t]
                let expected = spec.distances(from: s)[t].map(Double.init)
                for (name, heuristic) in [
                    ("Euclidean", Heuristic<AdjacencyList, Double>.euclideanDistance(to: goal) { $0[Position.self] }),
                    ("Manhattan", .manhattanDistance(to: goal) { $0[Position.self] }),
                ] {
                    let distance = graph.shortestDistance(
                        from: built.vertices[s],
                        to: goal,
                        using: .aStar(weight: .nonnegative(built.weight), heuristic: heuristic)
                    )
                    #expect(distance == expected, "\(name) distances between \(positions)")
                }
            }
        }

        @Test func signedStrategiesHandleNegativeEdgesWithoutNegativeCycles() async {
            let potentials = Gen.int(in: -4 ... 4).array(of: GraphGen.maximumVertices)
            await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, potentials) { base, pick, potentials in
                let spec = shifted(base, potentials: potentials)
                let s = pick % spec.vertexCount
                let built = Built(spec)
                let expected = spec.distances(from: s).map { $0.map(Double.init) }
                let source = built.vertices[s]
                let bellman = built.graph.shortestPaths(from: source, using: .bellmanFord(weight: built.weight))
                let spfa = built.graph.shortestPaths(from: source, using: .spfa(weight: built.weight))
                let johnson = built.graph.shortestPathsForAllPairs(using: .johnson(weight: built.weight))
                let floyd = built.graph.shortestPathsForAllPairs(using: .floydWarshall(weight: built.weight))
                let rows = [
                    ("Bellman–Ford", built.vertices.map { bellman.distance(to: $0)?.finiteValue }),
                    ("SPFA", built.vertices.map { spfa.distance(to: $0)?.finiteValue }),
                    ("Johnson", built.vertices.map { johnson.distance(from: source, to: $0)?.finiteValue }),
                    ("Floyd–Warshall", built.vertices.map { floyd.distance(from: source, to: $0)?.finiteValue }),
                ]
                for (name, actual) in rows {
                    #expect(actual == expected, "\(name) with shifted weights \(spec.arcs.map(\.weight))")
                }
                #expect(!bellman.hasNegativeCycle && !spfa.hasNegativeCycle, "no negative cycle exists")
            }
        }
    }
#endif

/// A graph is bipartite exactly when some two-coloring separates the endpoints of every edge. A loop rules that out.
@Test(.replaySeed) func bipartiteCheckMatchesExhaustiveTwoColoring() async {
    await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
        let built = Built(spec)
        let expected = spec.isTwoColorable
        #expect(built.graph.undirected().isBipartite() == expected)
        #expect(built.graph.isBipartite(using: .dfs()) == expected)
        #expect(built.graph.isBipartite(using: .bfs()) == expected)
        #expect(built.graph.isBipartite(using: .bfs().observing(.edgeExamined) { _ in }) == expected)
    }
}

/// `bipartition()` separates the ends of every edge whichever way it points, with the first vertex of each weak
/// component on the left. That leaves one possible answer, and none when a weak component has an odd cycle or a loop.
@Test(.replaySeed) func bipartitionStartsEachWeakComponentOnTheLeft() async {
    await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
        let built = Built(spec)
        let firsts = spec.weakComponents.compactMap { $0.min() }
        let left = (0 ..< (1 << spec.vertexCount)).first { mask in
            firsts.allSatisfy { spec.contains(mask, $0) } && spec.arcs.allSatisfy { spec.contains(mask, $0.source) != spec.contains(mask, $0.target) }
        }
        let expected = left.map { mask in
            [spec.vertices.filter { spec.contains(mask, $0) }, spec.vertices.filter { !spec.contains(mask, $0) }]
        }
        let directed = built.graph.bipartition().map { [$0.left.map(built.id).sorted(), $0.right.map(built.id).sorted()] }
        let undirected = built.graph.undirected().bipartition().map { [$0.left.map(built.id).sorted(), $0.right.map(built.id).sorted()] }
        #expect(directed == expected, "graph.bipartition()")
        #expect(undirected == expected, "graph.undirected().bipartition()")
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    @Suite(.replaySeed)
    struct PartitionAndOrderingProperties {

        /// The reported modularity must be the modularity of the partition that is returned with it.
        @Test func louvainReportsTheModularityOfItsPartition() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let result = built.graph.undirected().communities()
                let groups = result.communities.map { Set($0.map(built.id)) }
                let coveredVertices = groups.reduce(into: Set<Int>()) { $0.formUnion($1) }
                #expect(groups.map(\.count).reduce(0, +) == spec.vertexCount)
                #expect(coveredVertices == Set(spec.vertices))
                let m = Double(spec.arcs.count)
                var q = 0.0
                if m > 0 {
                    for group in groups {
                        let inside = Double(spec.arcs.filter { group.contains($0.source) && group.contains($0.target) }.count)
                        let degree = Double(group.reduce(0) { $0 + spec.incidence($1) })
                        q += inside / m - (degree / (2 * m)) * (degree / (2 * m))
                    }
                }
                #expect(abs(result.modularity - q) < 1e-9, "reported \(result.modularity), partition has \(q)")
            }
        }

        /// Louvain ends when no community gains from joining another as a whole. Joining `a` and `b` changes the
        /// modularity by the share of links between them minus the share that their degrees predict.
        @Test func noTwoLouvainCommunitiesShouldJoin() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 3), GraphGen.large(weights: 0 ... 3)) { small, large in
                for spec in [small, large] {
                    let built = Built(spec)
                    let undirected = built.graph.undirected()
                    let back = spec.arcs.map { Arc(source: $0.target, target: $0.source, weight: $0.weight) }
                    let plain = (spec.arcs + back).map { Arc(source: $0.source, target: $0.target, weight: 1) }
                    let results = [
                        ("directed", built.graph.communities(), spec.arcs.map { Arc(source: $0.source, target: $0.target, weight: 1) }),
                        ("undirected", undirected.communities(), plain),
                        ("weighted", built.graph.communities(using: .louvain().weighted(by: built.weight)), spec.arcs),
                        (
                            "weighted undirected",
                            undirected.communities(using: .louvain().weighted(by: undirected.costFromBase(built.weight))), spec.arcs + back
                        ),
                    ]
                    for (name, result, arcs) in results {
                        let count = result.communityCount
                        var links = Array(repeating: Array(repeating: 0, count: count), count: count)
                        for arc in arcs {
                            let start = result.communityIndex(for: built.vertices[arc.source])!
                            let end = result.communityIndex(for: built.vertices[arc.target])!
                            links[start][end] += arc.weight
                        }
                        let total = links.joined().reduce(0, +)
                        let out = links.map { $0.reduce(0, +) }
                        let into = (0 ..< count).map { c in links.reduce(0) { $0 + $1[c] } }
                        let joins = (0 ..< count).contains { a in
                            (0 ..< a).contains { b in total * (links[a][b] + links[b][a]) > out[a] * into[b] + out[b] * into[a] }
                        }
                        #expect(!joins, "\(name): two communities of \(spec.listing) should join")
                    }
                }
            }
        }

        /// Read backward, a smallest-last ordering removes a vertex of minimum remaining degree at every step.
        @Test func smallestLastOrderingRemovesMinimumDegreeVertices() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let order = built.graph.undirected().vertexOrder().orderedVertices.map(built.id)
                #expect(order.sorted() == Array(spec.vertices), "ordering is a permutation")
                var remaining = Set(spec.vertices)
                for (step, v) in order.reversed().enumerated() where remaining.contains(v) {
                    let degree = { (u: Int) in spec.incidence(u, within: remaining) }
                    let minimum = remaining.map(degree).min()!
                    #expect(degree(v) == minimum, "step \(step + 1) removes \(v) of degree \(degree(v)); minimum is \(minimum)")
                    remaining.remove(v)
                }
            }
        }
    }
#endif

extension GraphSpec {
    /// Edge endpoints at `v` among the remaining vertices: parallel edges count separately and a loop counts twice.
    func incidence(_ v: Int, within remaining: Set<Int>? = nil) -> Int {
        arcs.reduce(0) { total, arc in
            let other = { (u: Int) in remaining?.contains(u) ?? true }
            return total + (arc.source == v && other(arc.target) ? 1 : 0) + (arc.target == v && other(arc.source) ? 1 : 0)
        }
    }
}
