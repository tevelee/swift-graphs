import Foundation
import Graphs
import Testing

// Bounded-exhaustive checking, in the spirit of SmallCheck and the small-scope hypothesis: most
// defects show up on some small input, so every graph up to a size bound is checked instead of a
// random sample. Graphs come in order of vertex count, then edge count, and each check stops at its
// first failure, so a report names a smallest counterexample.

/// Every small graph of three kinds.
///
/// The default sizes take a few seconds. `EXHAUSTIVE=full` adds every loopless graph on four
/// vertices, a weight that separates one and two cheap edges, and multigraphs on three vertices,
/// and takes about half a minute.
enum SmallGraphs {
    static let full = ProcessInfo.processInfo.environment["EXHAUSTIVE"] == "full"

    /// Every graph on `vertexCount` vertices in which each ordered pair carries one of `choices`.
    /// A choice lists the weights of the pair's arcs: none, one, or two parallel arcs. Pairs include
    /// loops when `loops` is set.
    static func all(vertexCount: Int, loops: Bool, choices: [[Int]]) -> [GraphSpec] {
        let pairs = (0 ..< vertexCount).flatMap { s in (0 ..< vertexCount).filter { loops || $0 != s }.map { (s, $0) } }
        var digits = [Int](repeating: 0, count: pairs.count)
        var graphs: [GraphSpec] = []
        while true {
            var arcs: [Arc] = []
            for (digit, pair) in zip(digits, pairs) {
                arcs += choices[digit].map { Arc(source: pair.0, target: pair.1, weight: $0) }
            }
            graphs.append(GraphSpec(vertexCount: vertexCount, arcs: arcs))
            guard let next = digits.firstIndex(where: { $0 < choices.count - 1 }) else { break }
            for index in 0 ..< next { digits[index] = 0 }
            digits[next] += 1
        }
        return graphs.sorted { $0.arcs.count < $1.arcs.count }
    }

    static func upTo(_ maximum: Int, loops: Bool, choices: [[Int]]) -> [GraphSpec] {
        (0 ... maximum).flatMap { all(vertexCount: $0, loops: loops, choices: choices) }
    }

    /// Simple directed graphs with loops up to three vertices, and without loops on four. 531 graphs, 4,627 in full.
    static let simple = upTo(3, loops: true, choices: [[], [1]]) + (full ? all(vertexCount: 4, loops: false, choices: [[], [1]]) : [])

    /// Loopless graphs up to three vertices with weights 0 and 2, so that zero-weight ties occur and
    /// two edges can beat one. In full, weights 0, 1 and 3. 740 graphs, 4,114 in full.
    static let weighted = upTo(3, loops: false, choices: full ? [[], [0], [1], [3]] : [[], [0], [2]])

    /// Multigraphs with loops, where a pair can carry two parallel arcs of different weights.
    /// Up to two vertices, or three in full. 85 graphs, 19,768 in full.
    static let multi = upTo(full ? 3 : 2, loops: true, choices: [[], [1], [1, 2]])

    static var loopless: [GraphSpec] { (simple + multi).filter { !$0.hasLoops } }
}

/// Checks every graph in order and records only the first failure, which is a smallest counterexample.
func everyGraph(
    _ graphs: [GraphSpec],
    _ name: String,
    sourceLocation: SourceLocation = #_sourceLocation,
    _ problem: (GraphSpec) -> String?
) {
    for spec in graphs {
        guard let found = problem(spec) else { continue }
        Issue.record("\(name) fails on \(spec.testDescription): \(found)", sourceLocation: sourceLocation)
        return
    }
}

/// The name of the first condition that does not hold.
func violated(_ conditions: KeyValuePairs<String, Bool>) -> String? { conditions.first { !$0.value }?.key }

/// Component lists as sets of spec IDs, or nil when they do not cover every vertex exactly once.
func classes<Components: Sequence>(_ components: Components, _ built: Built) -> Set<Set<Int>>?
where Components.Element: Sequence<Built.Vertex> {
    let groups = components.map { $0.map(built.id) }
    guard groups.map(\.count).reduce(0, +) == built.spec.vertexCount else { return nil }
    return Set(groups.map(Set.init))
}

@Suite(.replaySeed)
struct ExhaustiveRepresentationChecks {
    @Test func undirectedOccurrencesWithEqualDescriptors() {
        everyGraph(SmallGraphs.multi, "equal undirected descriptors") { spec in
            // Drop weights so parallel arcs share the same InlineGraph descriptor.
            let graph = InlineGraph<Int, SimpleEdge<Int>>(vertices: spec.vertices) { vertex in
                spec.arcs.filter { $0.source == vertex }.map(\.target)
            }.indexingIncomingEdges().undirected()
            let components = spec.weakComponents
            let cyclic = spec.arcs.count > spec.vertexCount - components.count
            let region = graph.induced(by: spec.vertices.reversed())
            if region.edgeCount != spec.arcs.count { return "induced edge count" }
            if graph.isCyclic() != cyclic { return "cycle detection" }
            let forward = graph.reversed().filterEdges { !$0.flipped }
            if forward.exposesBothIncidences != spec.arcs.isEmpty { return "single orientation" }
            #if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
                var degree = Array(repeating: 0, count: spec.vertexCount)
                for arc in spec.arcs {
                    degree[arc.source] += 1
                    degree[arc.target] += 1
                }
                let incident = components.filter { group in group.contains { degree[$0] > 0 } }
                let connected = spec.vertexCount > 0 && incident.count <= 1
                let odd = degree.filter { !$0.isMultiple(of: 2) }.count
                let path = graph.eulerianPath()
                if (path != nil) != (connected && odd <= 2) { return "Eulerian path" }
                if let path, path.edges.count != spec.arcs.count { return "Eulerian coverage" }
                if (graph.eulerianCycle() != nil) != (connected && odd == 0) { return "Eulerian cycle" }
            #endif
            return nil
        }
    }

    @Test func representationsFollowEveryLaw() {
        everyGraph(SmallGraphs.simple + SmallGraphs.multi, "AdjacencyList and its views") { spec in
            let built = Built(spec)
            let arcs = spec.arcs.map { Endpoints(built.vertices[$0.source], built.vertices[$0.target]) }
            let reversed = arcs.map { Endpoints($0.destination, $0.source) }
            let broken = GraphLaws.violations {
                GraphLaws.incidence(built.graph, vertices: built.vertices, arcs: arcs, "AdjacencyList")
                GraphLaws.edgeList(built.graph, arcs: arcs, "AdjacencyList")
                GraphLaws.bidirectional(built.graph, arcs: arcs, "AdjacencyList")
                GraphLaws.adjacency(built.graph, "AdjacencyList")
                GraphLaws.incidence(built.graph.reversed(), vertices: built.vertices, arcs: reversed, "reversed")
                GraphLaws.bidirectional(built.graph.reversed(), arcs: reversed, "reversed")
                GraphLaws.incidence(built.graph.undirected(), vertices: built.vertices, arcs: arcs + reversed, "undirected")
                GraphLaws.bidirectional(built.graph.undirected(), arcs: arcs + reversed, "undirected", undirected: true)
                GraphLaws.lookup(built.graph.undirected(), arcs: arcs + reversed, "undirected")
            }
            return broken.first
        }
        everyGraph(SmallGraphs.simple, "AdjacencyMatrix") { spec in
            var matrix = AdjacencyMatrix()
            let vertices = spec.vertices.map { _ in matrix.addVertex() }
            for arc in spec.arcs { _ = matrix.addEdge(from: vertices[arc.source], to: vertices[arc.target]) }
            let arcs = spec.arcs.map { Endpoints(vertices[$0.source], vertices[$0.target]) }
            let broken = GraphLaws.violations {
                GraphLaws.all(matrix, vertices: vertices, arcs: arcs, "AdjacencyMatrix")
                GraphLaws.adjacency(matrix, "AdjacencyMatrix")
            }
            return broken.first
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Suite(.replaySeed)
    struct ExhaustiveConnectivityChecks {
        @Test func componentsMatchReachability() {
            everyGraph(SmallGraphs.simple + SmallGraphs.multi, "components") { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let strong = spec.strongComponents
                let weak = spec.weakComponents
                return violated([
                    "Tarjan": classes(built.graph.stronglyConnectedComponents(using: .tarjan()).components, built) == strong,
                    "Kosaraju": classes(built.graph.stronglyConnectedComponents(using: .kosaraju()).components, built) == strong,
                    "DFS components": classes(undirected.connectedComponents(using: .dfs()).components, built) == weak,
                    "union–find components": classes(undirected.connectedComponents(using: .unionFind()).components, built) == weak,
                    // The library calls the empty graph connected and a tree. Its documentation does not say so.
                    "isConnected": undirected.isConnected() == (weak.count <= 1),
                ])
            }
        }

        @Test func generationsMatchLongestIncomingChains() {
            // Four vertices allow two branches of different lengths to meet.
            // Every labeling matters since vertex order affects which branch finishes first.
            let graphs = SmallGraphs.all(vertexCount: 4, loops: false, choices: [[], [1]])
            everyGraph(graphs.filter { !$0.hasDirectedCycle }, "topological generations") { spec in
                func height(_ vertex: Int) -> Int {
                    let incoming = spec.arcs.filter { $0.target == vertex }
                    return incoming.map { height($0.source) + 1 }.max() ?? 0
                }
                let levels = Dictionary(grouping: spec.vertices, by: height)
                let expected = levels.keys.sorted().map { levels[$0, default: []] }
                let graph = InlineGraph(vertices: spec.vertices) { spec.outNeighbors($0) }
                let priority = graph.topologicalSort(using: .kahn().prioritizing(by: <))
                let supplied = TopologicalSortResult(sortedVertices: priority.sortedVertices)
                return violated([
                    "DFS": graph.topologicalGenerations(using: .dfs()) == expected,
                    "Kahn": graph.topologicalGenerations() == expected,
                    "prioritized Kahn": priority.generations(in: graph) == expected,
                    "supplied order": supplied.generations(in: graph) == expected,
                ])
            }
        }

        @Test func reductionRetainsOnlyCoverEdgesAfterOneRead() {
            everyGraph(SmallGraphs.simple + SmallGraphs.multi, "single-pass reduction") { spec in
                let reaches = spec.reaches
                for dfs in [false, true] {
                    var opened: Set<Int> = []
                    var repeated: Int?
                    let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
                        guard opened.insert(vertex).inserted else {
                            repeated = vertex
                            return []
                        }
                        return spec.outNeighbors(vertex)
                    }.withVertices(spec.vertices)
                    let result = dfs ? graph.transitiveReduction(using: .dfs()) : graph.transitiveReduction()
                    let name = dfs ? "DFS" : "Kahn"
                    if spec.hasDirectedCycle {
                        if result != nil { return "\(name) accepted a cycle" }
                        continue
                    }
                    guard let reduced = result else { return "\(name) rejected a DAG" }
                    for source in spec.vertices {
                        // A cover has no intermediate vertex. Equal parallel descriptors stay together.
                        let expected = spec.outNeighbors(source).filter { target in
                            !spec.vertices.contains { middle in
                                middle != source && middle != target && reaches[source][middle] && reaches[middle][target]
                            }
                        }
                        let actual = reduced.outgoingEdges(of: source).map(\.destination)
                        if let repeated { return "\(name) reopened row \(repeated)" }
                        if actual != expected { return "\(name) row \(source): \(actual) ≠ \(expected)" }
                    }
                }
                return nil
            }
        }

        @Test func cyclesAndOrdersMatchReachability() {
            everyGraph(SmallGraphs.simple + SmallGraphs.multi, "cycles and orders") { spec in
                let built = Built(spec)
                let cyclic = spec.hasDirectedCycle
                let kahn = built.graph.topologicalSort(using: .kahn())
                let dfs = built.graph.topologicalSort(using: .dfs())
                func respectsArcs(_ order: [Built.Vertex]) -> Bool {
                    let position = Dictionary(uniqueKeysWithValues: order.map(built.id).enumerated().map { ($1, $0) })
                    return position.count == spec.vertexCount && spec.arcs.allSatisfy { position[$0.source]! < position[$0.target]! }
                }
                return violated([
                    "isCyclic": built.graph.isCyclic() == cyclic,
                    "Kahn certificate": (try? kahn.verify(in: built.graph)) != nil,
                    "DFS certificate": (try? dfs.verify(in: built.graph)) != nil,
                    "Kahn cycle": kahn.hasCycle == cyclic,
                    "DFS cycle": dfs.hasCycle == cyclic,
                    "Kahn order": cyclic || respectsArcs(kahn.sortedVertices),
                    "DFS order": cyclic || respectsArcs(dfs.sortedVertices),
                ])
            }
        }

        @Test func cutVerticesBipartitenessAndTreesMatchDefinitions() {
            everyGraph(SmallGraphs.simple + SmallGraphs.multi, "cut vertices, bipartiteness and trees") { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let components = spec.weakComponents.count
                let cutVertices = Set(
                    spec.vertices.filter { v in
                        var removed = spec
                        removed.arcs = spec.arcs.filter { $0.source != v && $0.target != v }
                        return removed.weakComponents.count - 1 > components
                    }
                )
                var twoColorable = false
                for mask in 0 ..< (1 << spec.vertexCount) {
                    let left = spec.vertices.filter { spec.contains(mask, $0) }.map { built.vertices[$0] }
                    let right = spec.vertices.filter { !spec.contains(mask, $0) }.map { built.vertices[$0] }
                    let valid = spec.arcs.allSatisfy { spec.contains(mask, $0.source) != spec.contains(mask, $0.target) }
                    let accepted = (try? built.graph.verify(bipartition: (left: left, right: right))) != nil
                    if valid != accepted { return "bipartition verification for mask \(mask)" }
                    if valid { twoColorable = true }
                }
                if let cycle = undirected.findCycle() {
                    let accepted = (try? built.graph.verify(oddCycle: Array(cycle.vertices.dropLast()))) != nil
                    if accepted == cycle.edges.count.isMultiple(of: 2) { return "odd cycle verification" }
                }
                let tree = spec.vertexCount == 0 || (components == 1 && spec.arcs.count == spec.vertexCount - 1)
                return violated([
                    "articulation points": Set(undirected.articulationPoints().cutVertices.map(built.id)) == cutVertices,
                    "isBipartite": undirected.isBipartite() == twoColorable,
                    "isTree (DFS)": undirected.isTree(using: .dfs()) == tree,
                    "isTree (BFS)": undirected.isTree(using: .bfs()) == tree,
                    "isTree (single pass)": undirected.isTree(using: .singlePass()) == tree,
                ])
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
    @Suite(.replaySeed)
    struct ExhaustiveTourChecks {
        @Test func hamiltonianSearchesMatchEnumeration() {
            everyGraph(SmallGraphs.simple.filter { $0.vertexCount > 0 }, "backtracking Hamiltonian search") { base in
                let spec = base.symmetric
                let graph = Built(spec).graph
                return violated([
                    "cycle": spec.vertexCount < 3 || (graph.hamiltonianCycle(using: .backtracking()) != nil) == spec.hasHamiltonianWalk(closed: true),
                    "path": (graph.hamiltonianPath(using: .backtracking()) != nil) == spec.hasHamiltonianWalk(closed: false),
                ])
            }
        }

        /// Adding and removing vertices as reported gives the returned path, or an empty path if there is none.
        @Test func hamiltonianEventsReplayTheSearch() {
            everyGraph(SmallGraphs.simple + SmallGraphs.multi, "events of the Hamiltonian search") { spec in
                let graph = Built(spec).graph
                var path: [Built.Vertex] = []
                var isReplayable = true
                func replay(_ event: BacktrackingHamiltonianPath<AdjacencyList>.Event) {
                    switch event {
                        case .vertexAddedToPath(let vertex): path.append(vertex)
                        case .vertexRemovedFromPath(let vertex): if path.popLast() != vertex { isReplayable = false }
                        default: break
                    }
                }
                let anyStart = graph.hamiltonianPath(using: .backtracking().observing(replay))?.vertices ?? []
                guard isReplayable, path == anyStart else { return "the path is \(anyStart), and its events give \(path)" }
                path = []
                let cycle = graph.hamiltonianCycle(using: .backtracking().observing(replay))?.vertices ?? []
                guard isReplayable, path == cycle else { return "the cycle is \(cycle), and its events give \(path)" }
                return nil
            }
        }

        /// The degree shortcuts must agree with enumeration on every directed graph, with loops and
        /// parallel arcs, and on every undirected graph stored in both directions.
        @Test func hamiltonianShortcutsMatchEnumeration() {
            let directed = (SmallGraphs.simple + SmallGraphs.multi).filter { $0.vertexCount >= 3 }
            let graphs = (directed + directed.map(\.symmetric)).sorted { ($0.vertexCount, $0.arcs.count) < ($1.vertexCount, $1.arcs.count) }
            everyGraph(graphs, "hamiltonian.hasCycle()") { spec in
                Built(spec).graph.hasHamiltonianCycle() == spec.hasHamiltonianWalk(closed: true) ? nil : "disagrees with enumeration"
            }
            everyGraph(graphs, "hamiltonian.hasPath()") { spec in
                Built(spec).graph.hasHamiltonianPath() == spec.hasHamiltonianWalk(closed: false) ? nil : "disagrees with enumeration"
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
    @Suite(.replaySeed)
    struct ExhaustiveCliqueChecks {
        @Test func cliquesAreExactlyTheMaximalOnes() {
            everyGraph(SmallGraphs.simple + SmallGraphs.multi, "Bron–Kerbosch") { spec in
                let built = Built(spec)
                let weak = spec.maximalCliques
                var mutual = spec
                mutual.arcs.removeAll { edge in
                    !spec.arcs.contains { $0.source == edge.target && $0.target == edge.source }
                }
                let reciprocal = built.graph.maximalCliques(using: .bronKerbosch().requiringReciprocalEdges())
                func matches(_ answers: some Sequence<[Built.Vertex]>, _ expected: Set<Set<Int>>) -> Bool {
                    var remaining = expected
                    for clique in answers {
                        let members = Set(clique.map(built.id))
                        guard members.count == clique.count, remaining.remove(members) != nil else { return false }
                    }
                    return remaining.isEmpty
                }
                return violated([
                    "undirected view": matches(built.graph.undirected().cliques().cliques, weak),
                    "either direction": matches(built.graph.cliques().cliques, weak),
                    "both directions": matches(reciprocal, mutual.maximalCliques),
                ])
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    @Suite(.replaySeed)
    struct ExhaustiveIsomorphismChecks {
        /// Every graph is isomorphic to its reversal and to its rotation of vertex names.
        @Test func isomorphismFindsAMappingForRelabelings() {
            everyGraph(SmallGraphs.simple + SmallGraphs.multi, "isomorphism") { spec in
                let n = spec.vertexCount
                let relabelings = [spec.vertices.map { n - 1 - $0 }, spec.vertices.map { ($0 + 1) % n }]
                for mapping in relabelings {
                    let renamed = spec.relabeled(mapping)
                    let a = Built(spec)
                    let b = Built(renamed)
                    let strategies = [
                        ("VF2", a.graph.findIsomorphism(to: b.graph, using: .vf2())),
                        ("Weisfeiler–Lehman", a.graph.findIsomorphism(to: b.graph, using: .weisfeilerLehman())),
                        ("enhanced Weisfeiler–Lehman", a.graph.findIsomorphism(to: b.graph, using: .enhancedWeisfeilerLehman())),
                    ]
                    for (name, found) in strategies {
                        guard let found else { return "\(name) finds no mapping for \(mapping)" }
                        let image = a.vertices.map { found[$0].map(b.id) ?? -1 }
                        guard image.sorted() == Array(spec.vertices), spec.arcCodes(under: image) == renamed.arcCodes() else {
                            return "\(name) mapping \(image) does not preserve arcs"
                        }
                    }
                }
                return nil
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    @Suite(.replaySeed)
    struct ExhaustiveAnalysisChecks {
        @Test func coloringsAreProper() {
            everyGraph(SmallGraphs.loopless, "colorings") { spec in
                let built = Built(spec)
                let colorings = [
                    ("greedy", built.graph.coloring(using: .greedy())),
                    ("DSatur", built.graph.coloring(using: .dsatur())),
                    ("Welsh–Powell", built.graph.coloring(using: .welshPowell())),
                ]
                for (name, coloring) in colorings {
                    let colors = built.vertices.map(coloring.color(for:))
                    let proper = !colors.contains(nil) && spec.arcs.allSatisfy { colors[$0.source] != colors[$0.target] }
                    guard proper, coloring.isProper, coloring.colorCount == Set(colors).count else { return "\(name) \(colors)" }
                }
                return nil
            }
        }

        @Test func betweennessMatchesEnumeratedRoutes() {
            everyGraph(SmallGraphs.loopless, "betweenness") { spec in
                let built = Built(spec)
                let expected = spec.betweenness
                let raw = built.graph.centrality(using: .betweenness(normalized: false))
                let normalized = built.graph.centrality(using: .betweenness(normalized: true))
                let n = Double(spec.vertexCount)
                let scale = n > 2 ? 1 / ((n - 1) * (n - 2)) : 0
                for v in spec.vertices {
                    let rawValue = raw.values[built.vertices[v]] ?? .nan
                    let normalizedValue = normalized.values[built.vertices[v]] ?? .nan
                    guard abs(rawValue - expected[v]) < 1e-9, abs(normalizedValue - expected[v] * scale) < 1e-9 else {
                        return "vertex \(v): raw \(rawValue), normalized \(normalizedValue), expected \(expected[v])"
                    }
                }
                return nil
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Suite(.replaySeed)
    struct ExhaustivePathChecks {
        @Test func bidirectionalJoinsPreserveEachStep() {
            everyGraph(SmallGraphs.simple + SmallGraphs.multi, "bidirectional joins") { spec in
                let built = Built(spec)
                for s in spec.vertices {
                    let hops = spec.hops(from: s)
                    let source = built.vertices[s]
                    for t in spec.vertices {
                        let target = built.vertices[t]
                        let paths = [
                            ("BFS", built.graph.shortestPath(from: source, to: target, using: .bidirectionalBFS())),
                            ("Dijkstra", built.graph.shortestPath(from: source, to: target, using: .bidirectionalDijkstra(weight: .uniform(UInt(1))))),
                        ]
                        for (name, path) in paths {
                            guard path?.edges.count == hops[t] else { return "\(name) \(s)→\(t) hop count" }
                            if let path, let issue = built.walkProblem(path, from: s, to: t) {
                                return "\(name) \(s)→\(t) via \(path.edges.map(built.id)): \(issue)"
                            }
                        }
                    }
                }
                return nil
            }
        }

        @Test func predecessorViewsMatchOptimalWalks() {
            everyGraph(SmallGraphs.weighted + SmallGraphs.multi, "predecessor subgraphs") { spec in
                for source in spec.vertices {
                    let distance = spec.distances(from: source)
                    // An optimal walk can use only edges that preserve the best
                    // distance. The source has no incoming predecessor, even at cost zero.
                    let optimal = spec.arcs.indices.filter { index in
                        let arc = spec.arcs[index]
                        guard arc.target != source, let cost = distance[arc.source] else { return false }
                        return cost + arc.weight == distance[arc.target]
                    }
                    let reaches = GraphSpec(vertexCount: spec.vertexCount, arcs: optimal.map { spec.arcs[$0] }).reaches
                    let graph = SinglePassGraph(spec)
                    let cost = CostDefinition<SinglePassGraph, UInt> { edge, _ in UInt(spec.arcs[edge].weight) }
                    let saved = graph.shortestPaths(from: source, using: .dijkstra(weight: cost).recordingAllPredecessors())
                    for target in spec.vertices {
                        let query = "from \(source) to \(target)"
                        let result = saved.predecessorSubgraph(to: target, in: graph)
                        guard distance[target] != nil else {
                            if result != nil { return "unreachable view \(query)" }
                            continue
                        }
                        guard let view = result else { return "missing view \(query)" }
                        let vertices = spec.vertices.reversed().filter { distance[$0] != nil && reaches[$0][target] }
                        if Array(view.vertices()) != vertices { return "wrong vertices \(query)" }
                        for vertex in vertices {
                            let edges = optimal.filter { spec.arcs[$0].source == vertex && reaches[spec.arcs[$0].target][target] }
                            if Array(view.outgoingEdges(of: vertex)) != edges { return "wrong row at \(vertex) \(query)" }
                        }
                    }
                    if graph.reopened { return "reopened an input from \(source)" }
                }
                return nil
            }
        }

        @Test func distancesMatchTheReference() {
            everyGraph(SmallGraphs.weighted + SmallGraphs.multi, "distances") { spec in
                let built = Built(spec)
                let expected = spec.vertices.map { spec.distances(from: $0).map { $0.map(Double.init) } }
                let floyd = built.graph.shortestPathsForAllPairs(using: .floydWarshall(weight: built.weight))
                let johnson = built.graph.shortestPathsForAllPairs(using: .johnson(weight: built.weight))
                for s in spec.vertices {
                    let source = built.vertices[s]
                    let dijkstra = built.graph.shortestDistances(from: source, using: .dijkstra(weight: .nonnegative(built.weight)))
                    let saved = built.graph.shortestPaths(from: source, using: .dijkstra(weight: .nonnegative(built.weight)))
                    let bellmanFord = built.graph.shortestPaths(from: source, using: .bellmanFord(weight: built.weight))
                    let spfa = built.graph.shortestPaths(from: source, using: .spfa(weight: built.weight))
                    let hops = built.graph.shortestDistances(from: source)
                    if let problem = violated([
                        "Single-source Dijkstra from \(s)": built.vertices.map { saved.distance(to: $0)?.finiteValue } == expected[s],
                        "Dijkstra from \(s)": built.vertices.map { dijkstra[$0] } == expected[s],
                        "Bellman–Ford from \(s)": built.vertices.map { bellmanFord.distance(to: $0)?.finiteValue } == expected[s],
                        "SPFA from \(s)": built.vertices.map { spfa.distance(to: $0)?.finiteValue } == expected[s],
                        "Floyd–Warshall from \(s)": built.vertices.map { floyd.distance(from: source, to: $0)?.finiteValue } == expected[s],
                        "Johnson from \(s)": built.vertices.map { johnson.distance(from: source, to: $0)?.finiteValue } == expected[s],
                        "unweighted distances from \(s)": built.vertices.map { hops[$0] } == spec.hops(from: s),
                    ]) {
                        return problem
                    }
                }
                return nil
            }
        }

        @Test func pointToPointRoutesAreShortest() {
            everyGraph(SmallGraphs.weighted + SmallGraphs.multi, "point-to-point routes") { spec in
                let built = Built(spec)
                for s in spec.vertices {
                    let expected = spec.distances(from: s)
                    let source = built.vertices[s]
                    let saved = built.graph.shortestPaths(from: source, using: .dijkstra(weight: .nonnegative(built.weight)))
                    for t in spec.vertices {
                        let target = built.vertices[t]
                        let paths = [
                            ("Single-source Dijkstra", saved.path(to: target, in: built.graph)),
                            ("Dijkstra", built.graph.shortestPath(from: source, to: target, using: .dijkstra(weight: .nonnegative(built.weight)))),
                            (
                                "A*",
                                built.graph.shortestPath(from: source, to: target, using: .aStar(weight: .nonnegative(built.weight), heuristic: .uniform(0)))
                            ),
                            (
                                "bidirectional Dijkstra",
                                built.graph.shortestPath(from: source, to: target, using: .bidirectionalDijkstra(weight: .nonnegative(built.weight)))
                            ),
                            ("Bellman–Ford", built.graph.shortestPath(from: source, to: target, using: .bellmanFord(weight: built.weight))),
                        ]
                        for (name, path) in paths {
                            guard (path != nil) == (expected[t] != nil) else { return "\(name) \(s)→\(t) existence" }
                            if let path, built.walkProblem(path, from: s, to: t) != nil || built.cost(path) != expected[t] {
                                return "\(name) \(s)→\(t) returns \(path.edges.map(built.id)), not a shortest route"
                            }
                        }
                    }
                }
                return nil
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @Suite(.replaySeed)
    struct ExhaustiveOptimizationChecks {
        @Test func spanningForestsHaveMinimumWeight() {
            everyGraph(SmallGraphs.weighted + SmallGraphs.multi, "spanning forests") { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let costs = undirected.costFromBase(built.weight)
                let forests = [
                    ("Kruskal", undirected.minimumSpanningForest(using: .kruskal(weight: costs))),
                    ("Prim", undirected.minimumSpanningForest(using: .prim(weight: costs))),
                    ("Borůvka", undirected.minimumSpanningForest(using: .boruvka(weight: costs))),
                ]
                let trees = [
                    undirected.minimumSpanningTree(using: .kruskal(weight: costs)),
                    undirected.minimumSpanningTree(using: .prim(weight: costs)),
                    undirected.minimumSpanningTree(using: .boruvka(weight: costs)),
                ]
                for ((name, forest), tree) in zip(forests, trees) {
                    let components = spec.weakComponents.count
                    guard forest.treeCount == components, (tree != nil) == (components == 1) else {
                        return "\(name) disagrees with the component count"
                    }
                    if let tree, tree.edges() != forest.edges() || tree.totalWeight != forest.totalWeight {
                        return "\(name) changed the connected selection"
                    }
                    let ids = forest.edges().map { built.id($0.base) }
                    let chosen = GraphSpec(vertexCount: spec.vertexCount, arcs: ids.map { spec.arcs[$0] })
                    let weight = ids.reduce(0) { $0 + spec.arcs[$1].weight }
                    if let problem = violated([
                        "\(name) repeats an edge": Set(ids).count == ids.count,
                        "\(name) spans every component": chosen.weakComponents == spec.weakComponents,
                        "\(name) edge count": ids.count == spec.vertexCount - spec.weakComponents.count,
                        "\(name) weight is minimal": weight == spec.minimumForestWeight,
                        "\(name) reported weight": forest.totalWeight == Double(weight),
                    ]) {
                        return problem
                    }
                }
                let oneWay = built.graph.minimumSpanningForest(using: .prim(weight: built.weight))
                return violated([
                    "Prim spans every component of a directed graph": oneWay.treeCount == spec.weakComponents.count,
                    "Prim weight is minimal on a directed graph": oneWay.totalWeight == Double(spec.minimumForestWeight),
                ])
            }
        }

        @Test func observedFlowsMatchSharedDescriptors() {
            typealias Network = InlineGraph<Int, SimpleEdge<Int>>
            let graphs = SmallGraphs.all(vertexCount: 3, loops: false, choices: [[], [1], [1, 1]])
            everyGraph(graphs, "observed edge flows") { spec in
                let graph = Network(vertices: spec.vertices) { vertex in
                    spec.arcs.filter { $0.source == vertex }.map(\.target)
                }
                let expected = spec.minimumCutCapacity(from: 0, to: 2)
                var last: [SimpleEdge<Int>: Int] = [:]
                func agrees(_ strategy: some MaximumFlowAlgorithm<Network, Int>) -> Bool {
                    last.removeAll()
                    let result = graph.maximumFlow(from: 0, to: 2, using: strategy)
                    return result.flowValue == expected
                        && graph.edges().allSatisfy {
                            last[$0, default: 0] == result.flow(through: $0)
                        }
                }
                let edmonds = EdmondsKarp<Network, Int>(capacity: .uniform(1))
                let ford = FordFulkerson<Network, Int>(capacity: .uniform(1))
                let shortest = edmonds.observing { event in
                    if case .flowUpdated(let update) = event { last[update.edge] = update.flow }
                }
                if !agrees(shortest) { return "Edmonds–Karp" }
                for (name, policy) in [("BFS", ford), ("DFS", ford.augmentingPaths(using: .dfs()))] {
                    let observed = policy.observing { event in
                        if case .flowUpdated(let update) = event { last[update.edge] = update.flow }
                    }
                    if !agrees(observed) { return "Ford–Fulkerson (\(name))" }
                }
                return nil
            }
        }

        @Test func maximumFlowsEqualMinimumCuts() {
            everyGraph(SmallGraphs.weighted + SmallGraphs.multi, "maximum flows") { spec in
                let built = Built(spec)
                for s in spec.vertices {
                    for t in spec.vertices where t != s {
                        let expected = spec.minimumCutCapacity(from: s, to: t)
                        let source = built.vertices[s]
                        let sink = built.vertices[t]
                        let results = [
                            ("Ford–Fulkerson", built.graph.maximumFlow(from: source, to: sink, using: .fordFulkerson(capacity: built.capacity))),
                            ("Edmonds–Karp", built.graph.maximumFlow(from: source, to: sink, using: .edmondsKarp(capacity: built.capacity))),
                            ("Dinic", built.graph.maximumFlow(from: source, to: sink, using: .dinic(capacity: built.capacity))),
                        ]
                        for (name, result) in results {
                            let flows = built.edges.map(result.flow(through:))
                            var net = Array(repeating: 0, count: spec.vertexCount)
                            for (flow, arc) in zip(flows, spec.arcs) {
                                net[arc.source] += flow
                                net[arc.target] -= flow
                            }
                            let balance = spec.vertices.map { $0 == s ? expected : ($0 == t ? -expected : 0) }
                            if let problem = violated([
                                "\(name) \(s)→\(t) value \(result.flowValue) ≠ \(expected)": result.flowValue == expected,
                                "\(name) \(s)→\(t) capacity": zip(flows, spec.arcs).allSatisfy { (0 ... $1.weight).contains($0) },
                                "\(name) \(s)→\(t) conservation": net == balance,
                            ]) {
                                return problem
                            }
                        }
                    }
                }
                return nil
            }
        }

        @Test func stoerWagnerFindsAGlobalMinimumCut() {
            everyGraph(SmallGraphs.weighted + SmallGraphs.multi, "Stoer–Wagner") { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let result = undirected.minimumCut(using: .stoerWagner(weight: undirected.costFromBase(built.weight)))
                guard spec.vertexCount >= 2 else { return result == nil ? nil : "a cut of fewer than two vertices" }
                guard let result else { return "no cut" }
                let side = Set(result.partitionA.map(built.id))
                let other = Set(result.partitionB.map(built.id))
                let crossing = spec.arcs.indices.filter { side.contains(spec.arcs[$0].source) != side.contains(spec.arcs[$0].target) }
                let crossingWeight = crossing.reduce(0) { $0 + spec.arcs[$1].weight }
                let oneWay = built.graph.minimumCut(using: .stoerWagner(weight: built.weight))
                return violated([
                    "nontrivial bipartition": !side.isEmpty && !other.isEmpty && side.isDisjoint(with: other) && side.union(other) == Set(spec.vertices),
                    "minimum weight": result.cutWeight == Double(spec.globalMinimumCut),
                    "reported weight matches the sides": result.cutWeight == Double(crossingWeight),
                    "reported crossing edges": result.cutEdges.map { built.id($0.base) }.sorted() == crossing,
                    "the same cut without the undirected view": oneWay?.cutWeight == result.cutWeight && oneWay?.partitionA == result.partitionA,
                ])
            }
        }
    }
#endif
