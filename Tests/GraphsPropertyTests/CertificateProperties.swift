import Graphs
import PropertyBased
import Testing

// Certificate checks, after the certifying-algorithms approach of McConnell, Mehlhorn, Näher and
// Schweitzer. Each checker proves a result optimal on its own, with an argument that needs no
// reference solution: potentials for distances, a saturated cut for flows, the cycle property for
// spanning forests, a König vertex cover for matchings. The checkers run in about linear time, so
// these properties use graphs up to 60 vertices and 360 edges, beyond the reach of the exponential
// references elsewhere. A checker is short enough to read in full, or to prove correct once.

/// Inputs per certificate property: a fifth of `PROPERTY_ITERATIONS`, at least 20. Each large graph
/// costs as much as hundreds of small ones, and size, not count, is what these properties add.
let largeIterations = max(20, iterations / 5)

extension GraphGen {
    /// Directed multigraphs with up to 60 vertices and 360 edges.
    static func large(weights: ClosedRange<Int> = 0 ... 20, loops: Bool = true) -> Generator<GraphSpec, some SendableSequenceType> {
        zip(Replay.probe, Gen.int(in: 1 ... 60), zip(Gen.int(in: 0 ... 59), Gen.int(in: 0 ... 59), Gen.int(in: weights)).array(of: 0 ... 360))
            .map { _, span, raw in
                let arcs = raw.compactMap { source, target, weight -> Arc? in
                    let arc = Arc(source: source % span, target: target % span, weight: weight)
                    return loops || arc.source != arc.target ? arc : nil
                }
                return GraphSpec(vertexCount: span, arcs: arcs)
            }
    }

    /// A vertex selector for large graphs. Properties reduce it modulo the vertex count.
    static var largeVertex: Generator<Int, some SendableSequenceType> { Gen.int(in: 0 ... 59) }
}

extension GraphSpec {
    /// The indices of the arcs that leave and enter each vertex.
    var incidence: (outgoing: [[Int]], incoming: [[Int]]) {
        var outgoing = [[Int]](repeating: [], count: vertexCount)
        var incoming = [[Int]](repeating: [], count: vertexCount)
        for (index, arc) in arcs.enumerated() {
            outgoing[arc.source].append(index)
            incoming[arc.target].append(index)
        }
        return (outgoing, incoming)
    }
}

/// Independent checks that a result is optimal. Each returns a description of the first violation, or nil.
enum Certificates {
    /// Distances from `source` are exact when they are feasible potentials and every finite one is
    /// reached from the source over tight arcs. Feasibility bounds each distance from above by the
    /// shortest route, and a tight route realizes it.
    static func distances(_ spec: GraphSpec, from source: Int, _ distance: [Int?]) -> String? {
        guard distance[source] == 0 else { return "the source has distance \(String(describing: distance[source]))" }
        for arc in spec.arcs {
            guard let start = distance[arc.source] else { continue }
            guard let end = distance[arc.target], end <= start + arc.weight else {
                return "arc \(arc.source)→\(arc.target) of weight \(arc.weight) violates \(String(describing: distance[arc.target])) ≤ \(start) + \(arc.weight)"
            }
        }
        let outgoing = spec.incidence.outgoing
        var reached: Set<Int> = [source]
        var stack = [source]
        while let u = stack.popLast() {
            for arc in outgoing[u].map({ spec.arcs[$0] }) where !reached.contains(arc.target) {
                if let end = distance[arc.target], end == distance[u]! + arc.weight {
                    reached.insert(arc.target)
                    stack.append(arc.target)
                }
            }
        }
        let finite = Set(spec.vertices.filter { distance[$0] != nil })
        return reached == finite ? nil : "vertices \(finite.subtracting(reached).sorted()) have finite distances that no tight route explains"
    }

    /// A flow is maximum when it respects capacities and conservation and leaves the sink
    /// unreachable from the source in the residual graph. The reachable side is then a cut whose
    /// capacity equals the flow value.
    static func maximumFlow(_ spec: GraphSpec, from s: Int, to t: Int, flows: [Int], value: Int) -> String? {
        for (flow, arc) in zip(flows, spec.arcs) where !(0 ... arc.weight).contains(flow) {
            return "flow \(flow) on \(arc.source)→\(arc.target) exceeds capacity \(arc.weight)"
        }
        var net = [Int](repeating: 0, count: spec.vertexCount)
        for (flow, arc) in zip(flows, spec.arcs) {
            net[arc.source] += flow
            net[arc.target] -= flow
        }
        let balance = spec.vertices.map { $0 == s ? value : ($0 == t ? -value : 0) }
        guard net == balance else { return "conservation: net outflow \(net), expected \(balance)" }
        let (outgoing, incoming) = spec.incidence
        var reached: Set<Int> = [s]
        var stack = [s]
        while let u = stack.popLast() {
            for index in outgoing[u] where flows[index] < spec.arcs[index].weight && reached.insert(spec.arcs[index].target).inserted {
                stack.append(spec.arcs[index].target)
            }
            for index in incoming[u] where flows[index] > 0 && reached.insert(spec.arcs[index].source).inserted {
                stack.append(spec.arcs[index].source)
            }
        }
        return reached.contains(t) ? "an augmenting path reaches the sink" : nil
    }

    /// A spanning forest is minimum when it spans every component and no edge outside it is
    /// lighter than the heaviest forest edge on the path between its endpoints (the cycle property).
    static func minimumForest(_ spec: GraphSpec, chosen: [Int]) -> String? {
        guard Set(chosen).count == chosen.count else { return "an edge appears twice" }
        let forest = GraphSpec(vertexCount: spec.vertexCount, arcs: chosen.map { spec.arcs[$0] })
        guard chosen.count == spec.vertexCount - spec.weakComponents.count, forest.weakComponents == spec.weakComponents else {
            return "the edges do not form a spanning forest"
        }
        // The heaviest forest edge on the path between every pair of vertices, by a search from each vertex.
        var neighbors = [[(vertex: Int, weight: Int)]](repeating: [], count: spec.vertexCount)
        for edge in forest.arcs {
            neighbors[edge.source].append((edge.target, edge.weight))
            neighbors[edge.target].append((edge.source, edge.weight))
        }
        let heaviest = spec.vertices.map { start in
            var bottleneck = [Int?](repeating: nil, count: spec.vertexCount)
            bottleneck[start] = Int.min
            var stack = [start]
            while let u = stack.popLast() {
                for (v, weight) in neighbors[u] where bottleneck[v] == nil {
                    bottleneck[v] = max(bottleneck[u]!, weight)
                    stack.append(v)
                }
            }
            return bottleneck
        }
        let inForest = Set(chosen)
        for (index, arc) in spec.arcs.enumerated() where !inForest.contains(index) && arc.source != arc.target {
            if let bottleneck = heaviest[arc.source][arc.target], bottleneck > arc.weight {
                return "edge \(arc.source)–\(arc.target) of weight \(arc.weight) is lighter than forest edge \(bottleneck) on its cycle"
            }
        }
        return nil
    }

    /// Components are the strong components when each is strongly connected and no two of them
    /// reach each other, which holds when the graph of components is acyclic.
    static func strongComponents(_ spec: GraphSpec, _ components: [[Int]]) -> String? {
        guard components.map(\.count).reduce(0, +) == spec.vertexCount, Set(components.joined()) == Set(spec.vertices) else {
            return "the components do not partition the vertices"
        }
        var component = [Int](repeating: 0, count: spec.vertexCount)
        for (index, members) in components.enumerated() { for v in members { component[v] = index } }
        let (outgoing, incoming) = spec.incidence
        for (index, members) in components.enumerated() {
            guard let root = members.first else { return "an empty component" }
            for forward in [true, false] {
                var seen: Set<Int> = [root]
                var stack = [root]
                while let u = stack.popLast() {
                    for arc in (forward ? outgoing[u] : incoming[u]).map({ spec.arcs[$0] }) {
                        let next = forward ? arc.target : arc.source
                        if component[next] == index, seen.insert(next).inserted { stack.append(next) }
                    }
                }
                guard seen.count == members.count else { return "component \(members) is not strongly connected" }
            }
        }
        var indegree = [Int](repeating: 0, count: components.count)
        let links = Set(spec.arcs.map { [component[$0.source], component[$0.target]] }.filter { $0[0] != $0[1] })
        for link in links { indegree[link[1]] += 1 }
        var ready = components.indices.filter { indegree[$0] == 0 }
        var removed = 0
        while let c = ready.popLast() {
            removed += 1
            for link in links where link[0] == c {
                indegree[link[1]] -= 1
                if indegree[link[1]] == 0 { ready.append(link[1]) }
            }
        }
        return removed == components.count ? nil : "two components reach each other"
    }

    /// A matching is maximum when a vertex cover of the same size exists (König). The cover takes
    /// left vertices not reached by alternating paths from unmatched left vertices, and right
    /// vertices that are reached.
    static func maximumMatching(left: Int, right: Int, edges: [[Int]], partner: [Int?]) -> String? {
        let present = Set(edges)
        var size = 0
        for l in 0 ..< left {
            guard let r = partner[l] else { continue }
            guard partner[r] == l, present.contains([l, r]) else { return "partner of \(l) is \(r), which is not a matched edge" }
            size += 1
        }
        guard (left ..< left + right).allSatisfy({ r in partner[r].map { partner[$0] == r } ?? true }) else { return "partners are not symmetric" }
        var reached = Set((0 ..< left).filter { partner[$0] == nil })
        var stack = Array(reached)
        while let l = stack.popLast() {
            for edge in edges where edge[0] == l && partner[l] != edge[1] && reached.insert(edge[1]).inserted {
                if let next = partner[edge[1]], reached.insert(next).inserted { stack.append(next) }
            }
        }
        let cover = Set((0 ..< left).filter { !reached.contains($0) } + (left ..< left + right).filter { reached.contains($0) })
        guard edges.allSatisfy({ cover.contains($0[0]) || cover.contains($0[1]) }) else { return "the König set misses an edge" }
        return cover.count == size ? nil : "matching of \(size) pairs, smallest certified cover \(cover.count): an augmenting path exists"
    }
}

/// The checkers are the trusted part, so they are tested in both directions: they accept the
/// reference answers and reject answers that are wrong by a small change.
@Test(.replaySeed) func checkersAcceptReferenceAnswersAndRejectWrongOnes() async {
    await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 4), GraphGen.vertex, GraphGen.vertex) { spec, a, b in
        let s = a % spec.vertexCount
        let distances = spec.distances(from: s)
        #expect(Certificates.distances(spec, from: s, distances) == nil, "reference distances")
        for v in spec.vertices where v != s {
            for wrong in [distances[v].map { $0 + 1 }, distances[v].map { $0 - 1 }, distances[v] == nil ? 0 : nil] where wrong != distances[v] {
                var changed = distances
                changed[v] = wrong
                let rejected = Certificates.distances(spec, from: s, changed) != nil
                #expect(rejected, "distance \(String(describing: wrong)) to \(v) instead of \(String(describing: distances[v]))")
            }
        }

        if spec.vertexCount >= 2 {
            let t = (s + 1 + b % (spec.vertexCount - 1)) % spec.vertexCount
            let empty = [Int](repeating: 0, count: spec.arcs.count)
            let rejected = Certificates.maximumFlow(spec, from: s, to: t, flows: empty, value: 0) != nil
            #expect(rejected == (spec.minimumCutCapacity(from: s, to: t) > 0), "the empty flow is maximum exactly when no capacity crosses every cut")
        }

        // Kruskal in both weight orders gives a minimum and a maximum spanning forest.
        func kruskal(heaviestFirst: Bool) -> [Int] {
            var parent = Array(spec.vertices)
            func root(_ v: Int) -> Int { parent[v] == v ? v : root(parent[v]) }
            let order = spec.arcs.indices.sorted { heaviestFirst ? spec.arcs[$0].weight > spec.arcs[$1].weight : spec.arcs[$0].weight < spec.arcs[$1].weight }
            return order.filter { index in
                let (u, v) = (root(spec.arcs[index].source), root(spec.arcs[index].target))
                guard u != v else { return false }
                parent[u] = v
                return true
            }
        }
        let minimum = kruskal(heaviestFirst: false)
        let maximum = kruskal(heaviestFirst: true)
        #expect(Certificates.minimumForest(spec, chosen: minimum) == nil, "Kruskal's forest")
        let heavier = maximum.reduce(0) { $0 + spec.arcs[$1].weight } > spec.minimumForestWeight
        #expect((Certificates.minimumForest(spec, chosen: maximum) != nil) == heavier, "a heavier forest is rejected")
        if !minimum.isEmpty {
            #expect(Certificates.minimumForest(spec, chosen: Array(minimum.dropFirst())) != nil, "a forest missing an edge is rejected")
        }

        let strong = spec.strongComponents.map { $0.sorted() }
        #expect(Certificates.strongComponents(spec, strong) == nil, "reference components")
        if let split = strong.first(where: { $0.count > 1 }) {
            let parts = strong.filter { $0 != split } + [[split[0]], Array(split.dropFirst())]
            #expect(Certificates.strongComponents(spec, parts) != nil, "a split component is rejected")
        }
        let weak = spec.weakComponents.map { $0.sorted() }
        if weak.count < spec.vertexCount, weak.count != strong.count {
            #expect(Certificates.strongComponents(spec, weak) != nil, "weak components are rejected when they differ")
        }
    }
}

/// Distances as integers, or a marker that fails every certificate when a value is not a whole number.
private func integral(_ values: [Double?]) -> [Int?] { values.map { $0.map { Int(exactly: $0) ?? Int.min } } }

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Suite(.replaySeed)
    struct DistanceCertificates {
        @Test func singleSourceDistancesCarryACertificate() async {
            await propertyCheck(count: largeIterations, input: GraphGen.large(), GraphGen.largeVertex) { spec, pick in
                let s = pick % spec.vertexCount
                let built = Built(spec)
                let source = built.vertices[s]
                let dijkstra = built.graph.shortestDistances(from: source, using: .dijkstra(weight: .nonnegative(built.weight)))
                let bellmanFord = built.graph.shortestPaths(from: source, using: .bellmanFord(weight: built.weight))
                let spfa = built.graph.shortestPaths(from: source, using: .spfa(weight: built.weight))
                let results = [
                    ("Dijkstra", built.vertices.map { dijkstra[$0] }),
                    ("Bellman–Ford", built.vertices.map { bellmanFord.distance(to: $0)?.finiteValue }),
                    ("SPFA", built.vertices.map { spfa.distance(to: $0)?.finiteValue }),
                ]
                for (name, distances) in results {
                    let problem = Certificates.distances(spec, from: s, integral(distances))
                    #expect(problem == nil, "\(name): \(problem ?? "")")
                }
            }
        }

        @Test func allPairsDistancesCarryACertificate() async {
            await propertyCheck(count: largeIterations, input: GraphGen.large()) { spec in
                let built = Built(spec)
                let floyd = built.graph.shortestPathsForAllPairs(using: .floydWarshall(weight: built.weight))
                let johnson = built.graph.shortestPathsForAllPairs(using: .johnson(weight: built.weight))
                for (name, result) in [("Floyd–Warshall", floyd), ("Johnson", johnson)] {
                    for s in spec.vertices {
                        let distances = built.vertices.map { result.distance(from: built.vertices[s], to: $0)?.finiteValue }
                        let problem = Certificates.distances(spec, from: s, integral(distances))
                        #expect(problem == nil, "\(name) from \(s): \(problem ?? "")")
                        if problem != nil { return }
                    }
                }
            }
        }

        /// Point-to-point routes must be walks whose cost equals the certified distance.
        @Test func pointToPointRoutesMatchCertifiedDistances() async {
            await propertyCheck(count: largeIterations, input: GraphGen.large(), GraphGen.largeVertex, GraphGen.largeVertex) { spec, a, b in
                let s = a % spec.vertexCount
                let t = b % spec.vertexCount
                let built = Built(spec)
                let source = built.vertices[s]
                let target = built.vertices[t]
                let reference = integral(
                    built.vertices.map { built.graph.shortestDistances(from: source, using: .dijkstra(weight: .nonnegative(built.weight)))[$0] }
                )
                let certified = Certificates.distances(spec, from: s, reference) == nil
                #expect(certified, "Dijkstra's distances carry no certificate")
                let paths = [
                    (
                        "A*", ".aStar(weight: .nonnegative(.property(\\.weight)), heuristic: .uniform(0))",
                        built.graph.shortestPath(from: source, to: target, using: .aStar(weight: .nonnegative(built.weight), heuristic: .uniform(0)))
                    ),
                    (
                        "bidirectional Dijkstra", ".bidirectionalDijkstra(weight: .nonnegative(.property(\\.weight)))",
                        built.graph.shortestPath(from: source, to: target, using: .bidirectionalDijkstra(weight: .nonnegative(built.weight)))
                    ),
                    (
                        "Dijkstra", ".dijkstra(weight: .nonnegative(.property(\\.weight)))",
                        built.graph.shortestPath(from: source, to: target, using: .dijkstra(weight: .nonnegative(built.weight)))
                    ),
                ]
                for (name, algorithm, path) in paths {
                    let problem = path.flatMap { built.walkProblem($0, from: s, to: t) }
                    let holds = problem == nil && path.map(built.cost) == reference[t]
                    verify(
                        holds,
                        else: Counterexample(
                            summary: "\(name) returned \(path == nil ? "no route" : "a wrong route") from \(s) to \(t)",
                            call: "graph.shortestPath(from: v[\(s)], to: v[\(t)], using: \(algorithm))",
                            spec: spec,
                            expected: reference[t].map { "a route of cost \($0) (certified distances)" } ?? "no path",
                            actual: built.describe(path) + (problem.map { " (\($0))" } ?? ""),
                            assertion: reference[t].map { "result.map { $0.edges.reduce(0.0) { $0 + graph[$1].weight } } == \($0)" } ?? "result == nil"
                        )
                    )
                }
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @Suite(.replaySeed)
    struct OptimizationCertificates {
        @Test func maximumFlowsCarryASaturatedCut() async {
            await propertyCheck(count: largeIterations, input: GraphGen.large(), GraphGen.largeVertex, GraphGen.largeVertex) { spec, a, b in
                guard spec.vertexCount >= 2 else { return }
                let s = a % spec.vertexCount
                let t = (s + 1 + b % (spec.vertexCount - 1)) % spec.vertexCount
                let built = Built(spec)
                let source = built.vertices[s]
                let sink = built.vertices[t]
                let results = [
                    ("Ford–Fulkerson", built.graph.flow(from: source, to: sink).maximum(using: .fordFulkerson(capacity: built.capacity))),
                    ("Edmonds–Karp", built.graph.flow(from: source, to: sink).maximum(using: .edmondsKarp(capacity: built.capacity))),
                    ("Dinic", built.graph.flow(from: source, to: sink).maximum(using: .dinic(capacity: built.capacity))),
                ]
                for (name, result) in results {
                    #expect(throws: Never.self) {
                        try result.verify(in: built.graph, from: source, to: sink, capacity: built.capacity)
                    }
                    let flows = built.edges.map(result.flow(through:))
                    let problem = Certificates.maximumFlow(spec, from: s, to: t, flows: flows, value: result.flowValue)
                    #expect(problem == nil, "\(name) \(s)→\(t): \(problem ?? "")")
                }
            }
        }

        /// Flow can use an undirected edge either way, as if the graph stored it once in each direction.
        @Test func undirectedFlowsCarryASaturatedCut() async {
            await propertyCheck(count: largeIterations, input: GraphGen.large(), GraphGen.largeVertex, GraphGen.largeVertex) { spec, a, b in
                guard spec.vertexCount >= 2 else { return }
                let s = a % spec.vertexCount
                let t = (s + 1 + b % (spec.vertexCount - 1)) % spec.vertexCount
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let capacity = undirected.costFromBase(built.capacity)
                let source = built.vertices[s]
                let sink = built.vertices[t]
                var both = spec
                both.arcs += spec.arcs.map { Arc(source: $0.target, target: $0.source, weight: $0.weight) }
                let results = [
                    ("Ford–Fulkerson", undirected.flow(from: source, to: sink).maximum(using: .fordFulkerson(capacity: capacity))),
                    ("Edmonds–Karp", undirected.flow(from: source, to: sink).maximum(using: .edmondsKarp(capacity: capacity))),
                    ("Dinic", undirected.flow(from: source, to: sink).maximum(using: .dinic(capacity: capacity))),
                ]
                for (name, result) in results {
                    #expect(throws: Never.self) {
                        try result.verify(in: undirected, from: source, to: sink, capacity: capacity)
                    }
                    let directions = [false, true].map { flipped in
                        built.edges.map { result.flow(through: .init(base: $0, flipped: flipped)) }
                    }
                    let problem = Certificates.maximumFlow(both, from: s, to: t, flows: directions[0] + directions[1], value: result.flowValue)
                    #expect(problem == nil, "\(name) \(s)–\(t): \(problem ?? "")")
                    #expect(zip(directions[0], directions[1]).allSatisfy { $0 == 0 || $1 == 0 }, "\(name) uses an edge in one direction")
                }
            }
        }

        @Test func spanningForestsSatisfyTheCycleProperty() async {
            await propertyCheck(count: largeIterations, input: GraphGen.large()) { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let costs = undirected.costFromBase(built.weight)
                let forests = [
                    ("Kruskal", undirected.minimumSpanningForest(using: .kruskal(weight: costs))),
                    ("Prim", undirected.minimumSpanningForest(using: .prim(weight: costs))),
                    ("Borůvka", undirected.minimumSpanningForest(using: .boruvka(weight: costs))),
                ]
                for (name, forest) in forests {
                    let chosen = forest.edges().map { built.id($0.base) }
                    let problem = Certificates.minimumForest(spec, chosen: chosen)
                    #expect(problem == nil, "\(name): \(problem ?? "")")
                    let weight = chosen.reduce(0) { $0 + spec.arcs[$1].weight }
                    #expect(forest.totalWeight == Double(weight), "\(name) reported weight")

                    // A certificate checks the selected links. Also probe every original
                    // incidence through the result, including the rejected alternatives.
                    let accepted = Set(chosen)
                    for vertex in built.vertices {
                        let valid = undirected.outgoingEdges(of: vertex).allSatisfy { edge in
                            let kept = accepted.contains(built.id(edge.base))
                            let destination = undirected.destination(of: edge)
                            return forest.contains(edge: edge) == kept
                                && forest.source(of: edge) == (kept ? vertex : nil)
                                && forest.destination(of: edge) == (kept ? destination : nil)
                                && (!kept || destination.flatMap { forest.edge(from: vertex, to: $0) } == edge)
                        }
                        #expect(valid, "\(name), vertex \(built.id(vertex)), \(spec.listing), seed \(Replay.currentSeed ?? "unknown")")
                    }
                }
            }
        }

        /// The global minimum cut of an undirected graph is the smallest certified maximum flow from
        /// one fixed vertex to any other, with each edge usable in both directions.
        @Test func stoerWagnerMatchesCertifiedFlows() async {
            await propertyCheck(count: largeIterations, input: GraphGen.large(loops: false)) { spec in
                guard spec.vertexCount >= 2 else { return }
                let built = Built(spec)
                let undirected = built.graph.undirected()
                guard let result = undirected.minimumCut(using: .stoerWagner(weight: undirected.costFromBase(built.weight))) else {
                    Issue.record("no cut for \(spec.vertexCount) vertices")
                    return
                }
                var both = spec
                both.arcs += spec.arcs.map { Arc(source: $0.target, target: $0.source, weight: $0.weight) }
                let doubled = Built(both)
                var smallest = Int.max
                for t in 1 ..< spec.vertexCount {
                    let flow = doubled.graph.flow(from: doubled.vertices[0], to: doubled.vertices[t]).maximum(using: .dinic(capacity: doubled.capacity))
                    let flows = doubled.edges.map(flow.flow(through:))
                    let problem = Certificates.maximumFlow(both, from: 0, to: t, flows: flows, value: flow.flowValue)
                    #expect(problem == nil, "Dinic 0→\(t): \(problem ?? "")")
                    smallest = min(smallest, flow.flowValue)
                }
                let side = Set(result.partitionA.map(built.id))
                let crossing = spec.arcs.filter { side.contains($0.source) != side.contains($0.target) }.reduce(0) { $0 + $1.weight }
                #expect(result.cutWeight == Double(smallest), "cut weight \(result.cutWeight), certified minimum \(smallest)")
                #expect(result.cutWeight == Double(crossing), "reported weight matches the reported sides")
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Test(.replaySeed) func strongComponentsCarryACertificate() async {
        await propertyCheck(count: largeIterations, input: GraphGen.large()) { spec in
            let built = Built(spec)
            let results = [
                ("Tarjan", built.graph.stronglyConnectedComponents(using: .tarjan())),
                ("Kosaraju", built.graph.stronglyConnectedComponents(using: .kosaraju())),
            ]
            for (name, result) in results {
                let problem = Certificates.strongComponents(spec, result.components.map { $0.map(built.id) })
                #expect(problem == nil, "\(name): \(problem ?? "")")
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || (GRAPHS_OPTIMIZATION && GRAPHS_BIPARTITE_GRAPH)
    @Test(.replaySeed) func hopcroftKarpMatchingsCarryAKonigCover() async {
        let sides = zip(Replay.probe, Gen.int(in: 0 ... 30), Gen.int(in: 0 ... 30)).map { _, left, right in (left, right) }
        let pairs = zip(Gen.int(in: 0 ... 29), Gen.int(in: 0 ... 29)).array(of: 0 ... 200)
        await propertyCheck(count: iterations, input: sides, pairs) { sides, pairs in
            let (left, right) = sides
            guard left > 0, right > 0 else { return }
            let edges = Array(Set(pairs.map { [$0.0 % left, left + $0.1 % right] })).sorted { $0.lexicographicallyPrecedes($1) }
            var graph = BipartiteAdjacencyList()
            let vertices = (0 ..< left).map { _ in graph.addVertex(to: .left) } + (0 ..< right).map { _ in graph.addVertex(to: .right) }
            for edge in edges { _ = graph.addEdge(from: vertices[edge[0]], to: vertices[edge[1]]) }
            let ids = Dictionary(uniqueKeysWithValues: vertices.enumerated().map { ($1, $0) })
            let result = graph.maximumMatching(using: .hopcroftKarp())
            do {
                let cover = try result.verify(in: graph)
                #expect(cover.count == result.matchingSize)
                #expect(edges.allSatisfy { cover.contains(vertices[$0[0]]) || cover.contains(vertices[$0[1]]) })
            } catch {
                Issue.record("Matching verification failed with \(error)")
            }
            let partner = vertices.map { result.partner(of: $0).flatMap { ids[$0] } }
            let problem = Certificates.maximumMatching(left: left, right: right, edges: edges, partner: partner)
            #expect(problem == nil, "\(problem ?? "")")
            #expect(result.matchingSize == partner.prefix(left).compactMap(\.self).count, "reported size")
            #expect(result.matchingEdges.count == result.matchingSize, "reported edges")
        }
    }
#endif
