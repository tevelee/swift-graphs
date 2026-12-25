import Graphs
import PropertyBased
import Testing

/// Traversal orders and event streams checked against reachability, unweighted distances and the
/// rules of depth-first search: discovery and finish times nest like parentheses, and every examined
/// edge gets the one classification its target's state calls for.
@Suite(.replaySeed)
struct TraversalProperties {
    /// Materializing a lazy graph keeps every discovered vertex and every edge between them, once, whatever
    /// the traversal: the reachable graph for unbounded traversals, and the vertices within the depth bound
    /// for depth-limited ones, as documented.
    @Test func materializingALazyGraphKeepsEveryDiscoveredEdgeOnce() async {
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            let kinds = 0 ... 6
        #else
            let kinds = 0 ... 5
        #endif
        let strategies = zip(Gen.int(in: kinds), Gen.int(in: 0 ... 3))
        await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, strategies) { spec, a, pick in
            let (kind, depth) = pick
            let s = a % spec.vertexCount
            let table = spec.vertices.map { v in spec.arcs.filter { $0.source == v }.map(\.target) }
            let lazy = LazyIncidenceGraph(neighbors: { table[$0] })
            let name: String
            let materialized: AdjacencyList
            let order: [Int]
            switch kind {
                case 0: (name, materialized, order) = (".bfs()", lazy.materialize(from: s, using: .bfs()), lazy.traverse(from: s, using: .bfs()).vertices)
                case 1: (name, materialized, order) = (".dfs()", lazy.materialize(from: s, using: .dfs()), lazy.traverse(from: s, using: .dfs()).vertices)
                case 2:
                    name = ".dfs(order: .postorder)"
                    materialized = lazy.materialize(from: s, using: .dfs(order: .postorder))
                    order = lazy.traverse(from: s, using: .dfs(order: .postorder)).vertices
                case 3:
                    name = ".iterativelyDeepeningDFS()"
                    materialized = lazy.materialize(from: s, using: .iterativelyDeepeningDFS())
                    order = lazy.traverse(from: s, using: .iterativelyDeepeningDFS()).vertices
                #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                    case 6:
                        name = ".bestFirst(heuristic: .uniform(0))"
                        materialized = lazy.materialize(from: s, using: .bestFirst(heuristic: .uniform(0)))
                        order = lazy.traverse(from: s, using: .bestFirst(heuristic: .uniform(0))).vertices
                #endif
                case 4:
                    name = ".dfs().withinDepth(\(depth), revisiting: .whenShallower)"
                    materialized = lazy.materialize(from: s, using: .dfs().withinDepth(UInt(depth), revisiting: .whenShallower))
                    order = lazy.traverse(from: s, using: .dfs().withinDepth(UInt(depth), revisiting: .whenShallower)).vertices
                default:
                    name = ".iterativelyDeepeningDFS(maxDepth: \(depth))"
                    materialized = lazy.materialize(from: s, using: .iterativelyDeepeningDFS(maxDepth: UInt(depth)))
                    order = lazy.traverse(from: s, using: .iterativelyDeepeningDFS(maxDepth: UInt(depth))).vertices
            }
            let bound = (4 ... 5).contains(kind) ? depth : Int.max
            let hops = spec.hops(from: s)
            let discovered = Set(spec.vertices.filter { hops[$0].map { $0 <= bound } ?? false })
            let expected = spec.arcs.filter { discovered.contains($0.source) && discovered.contains($0.target) }
                .map { [$0.source, $0.target] }.sorted { $0.lexicographicallyPrecedes($1) }
            var seen: [Int] = []
            for v in order where !seen.contains(v) { seen.append(v) }
            let position = Dictionary(uniqueKeysWithValues: materialized.vertices().enumerated().map { ($1, $0) })
            let actual = materialized.edges().map { e in [materialized.source(of: e)!, materialized.destination(of: e)!].map { seen[position[$0]!] } }
                .sorted { $0.lexicographicallyPrecedes($1) }
            verify(
                Set(seen) == discovered && materialized.vertexCount == discovered.count && actual == expected,
                else: Counterexample(
                    summary: "materialize(from:using: \(name)) does not keep every discovered edge once",
                    representation: "LazyIncidenceGraph",
                    call: "graph.materialize(from: \(s), using: \(name)).edgeCount",
                    spec: spec,
                    expected: "\(discovered.count) vertices; edges \(expected.map { "\($0[0])→\($0[1])" })",
                    actual: "\(materialized.vertexCount) vertices; edges \(actual.map { "\($0[0])→\($0[1])" })",
                    assertion: "result == \(expected.count)",
                    setup: ["let table = \(table)", "let graph = LazyIncidenceGraph(neighbors: { table[$0] })"]
                )
            )
        }
    }

    /// BFS lists the reachable vertices once each, the source first and in nondecreasing distance, and
    /// examines every outgoing edge of each listed vertex once, in adjacency order.
    @Test func bfsVisitsReachableVerticesLayerByLayer() async {
        await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex) { spec, pick in
            let s = pick % spec.vertexCount
            let built = Built(spec)
            let result = built.graph.traverse(from: built.vertices[s], using: .bfs())
            let order = result.vertices.map(built.id)
            let distance = spec.hops(from: s)
            let reachable = spec.vertices.filter { distance[$0] != nil }
            let expectedEdges = order.flatMap { v in built.graph.outgoingEdges(of: built.vertices[v]).map(built.id) }
            let layered = order.first == s && order.map { distance[$0] ?? -1 } == order.map { distance[$0] ?? -1 }.sorted()
            verify(
                Set(order) == Set(reachable) && order.count == reachable.count && layered && result.edges.map(built.id) == expectedEdges,
                else: Counterexample(
                    summary: "BFS does not visit the reachable vertices layer by layer",
                    call: "graph.traverse(from: v[\(s)], using: .bfs())",
                    spec: spec,
                    expected: "vertices \(reachable) by distance \(reachable.map { distance[$0]! }) from \(s); edges \(expectedEdges)",
                    actual: "vertices \(order); edges \(result.edges.map(built.id))",
                    assertion: "result.vertices.count == \(reachable.count)"
                )
            )
        }
    }

    /// Depth-first events follow the parenthesis theorem and classify every examined edge once.
    @Test func dfsEventsNestAndClassifyEveryEdge() async {
        await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex) { spec, pick in
            let s = pick % spec.vertexCount
            let built = Built(spec)
            var events: [String] = []
            var log: [DFSRecord] = []
            let observation = AlgorithmObservation<DepthFirstSearch<AdjacencyList>.Event> { event in
                switch event {
                    case .vertexDiscovered(let v): log.append(.discovered(built.id(v)))
                    case .vertexExamined(let v): log.append(.examined(built.id(v)))
                    case .edgeExamined(let e): log.append(.edge(built.id(e), "examined"))
                    case .treeEdgeTraversed(let e): log.append(.edge(built.id(e), "tree"))
                    case .backEdgeTraversed(let e): log.append(.edge(built.id(e), "back"))
                    case .forwardEdgeTraversed(let e): log.append(.edge(built.id(e), "forward"))
                    case .crossEdgeTraversed(let e): log.append(.edge(built.id(e), "cross"))
                    case .vertexFinished(let v): log.append(.finished(built.id(v)))
                }
            }
            let preorder = OrderedDepthFirstSearch<AdjacencyList>(order: .preorder).traverse(from: built.vertices[s], in: built.graph, observation: observation)
            let postorder = built.graph.traverse(from: built.vertices[s], using: .dfs(order: .postorder)).vertices.map(built.id)
            events = log.map(\.description)
            let problem =
                DFSRecord.problem(log, spec: spec, source: s, adjacency: { built.graph.outgoingEdges(of: built.vertices[$0]).map(built.id) })
                ?? DFSRecord.orderProblem(log, preorder: preorder.vertices.map(built.id), postorder: postorder)
            verify(
                problem == nil,
                else: Counterexample(
                    summary: "depth-first search events break the DFS contract: \(problem ?? "")",
                    call: "graph.traverse(from: v[\(s)], using: .dfs())",
                    spec: spec,
                    expected: "nested discover and finish events, each examined edge classified once as its target's state requires",
                    actual: "events " + events.joined(separator: " ")
                )
            )
        }
    }

    /// Depth-limited DFS reaches exactly the vertices within `maxDepth` edges of the source, each once.
    /// Iterative deepening does too, and lists them in nondecreasing distance.
    @Test func depthBoundedSearchesReachExactlyTheVerticesWithinTheBound() async {
        await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, Gen.int(in: -1 ... 5)) { spec, pick, bound in
            let s = pick % spec.vertexCount
            let built = Built(spec)
            let distance = spec.hops(from: s)
            let maxDepth = bound < 0 ? nil : UInt(bound)
            let expected = spec.vertices.filter { v in distance[v].map { d in maxDepth.map { d <= $0 } ?? true } ?? false }
            var runs: [(name: String, call: String, order: [Int])] = []
            if let maxDepth {
                let source = built.vertices[s]
                let strategy = ".dfs().withinDepth(\(maxDepth), revisiting: .whenShallower)"
                let limited = built.graph.traverse(from: source, using: .dfs().withinDepth(maxDepth, revisiting: .whenShallower))
                runs.append(("depth-limited DFS", "graph.traverse(from: v[\(s)], using: \(strategy))", limited.vertices.map(built.id)))
                let visits = built.graph.search(from: source, using: .dfs().withinDepth(maxDepth, revisiting: .whenShallower))
                var depths: [Int: Int] = [:]
                for visit in visits {
                    let vertex = built.id(visit.currentVertex)
                    let depth = Int(visit.depth())
                    verify(
                        depth <= maxDepth && depth < (depths[vertex] ?? .max),
                        else: Counterexample(
                            summary: "DFS exceeded its depth bound or reopened a vertex without improving its depth",
                            call: "graph.search(from: v[\(s)], using: \(strategy))",
                            spec: spec,
                            expected: "a depth at most \(maxDepth) and below \(depths[vertex] ?? .max)",
                            actual: "vertex \(vertex) at depth \(depth)"
                        )
                    )
                    depths[vertex] = depth
                }
                let expectedDepths = Dictionary(uniqueKeysWithValues: expected.map { ($0, distance[$0]!) })
                verify(
                    depths == expectedDepths,
                    else: Counterexample(
                        summary: "the final DFS visits do not match minimum hop counts",
                        call: "graph.search(from: v[\(s)], using: \(strategy))",
                        spec: spec,
                        expected: "\(expectedDepths)",
                        actual: "\(depths)"
                    )
                )
            }
            let deepening = built.graph.traverse(from: built.vertices[s], using: .iterativelyDeepeningDFS(maxDepth: maxDepth))
            let deepeningCall = "graph.traverse(from: v[\(s)], using: .iterativelyDeepeningDFS(maxDepth: \(maxDepth.map(String.init) ?? "nil")))"
            runs.append(("iterative deepening", deepeningCall, deepening.vertices.map(built.id)))
            for run in runs {
                let distances = run.order.map { distance[$0] ?? -1 }
                let ordered = run.name != "iterative deepening" || distances == distances.sorted()
                verify(
                    Set(run.order) == Set(expected) && run.order.count == expected.count && run.order.first == s && ordered,
                    else: Counterexample(
                        summary: "\(run.name) does not reach exactly the vertices within \(maxDepth.map { "\($0) edges" } ?? "reach")",
                        call: run.call,
                        spec: spec,
                        expected: "vertices \(expected) at distances \(expected.map { distance[$0]! })",
                        actual: "vertices \(run.order) at distances \(distances)",
                        assertion: "result.vertices.count == \(expected.count)"
                    )
                )
            }
        }
    }

    /// A policy that rejects some edges limits every traversal to the vertices reachable through the others.
    @Test func traversalPoliciesRestrictReachability() async {
        let allowed = Gen.bool.array(of: 14)
        await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex, allowed) { spec, pick, allowed in
            let s = pick % spec.vertexCount
            let built = Built(spec)
            let ids = built.edgeIDs
            var restricted = spec
            restricted.arcs = spec.arcs.indices.filter { allowed[$0] }.map { spec.arcs[$0] }
            let distance = restricted.hops(from: s)
            let expected = spec.vertices.filter { distance[$0] != nil }
            let limit = UInt(spec.vertexCount)
            let runs: [(String, [Built.Vertex])] = [
                ("bfs()", built.graph.traverse(from: built.vertices[s], using: BreadthFirstSearch().allowingTraversal { allowed[ids[$0.via]!] }).vertices),
                (
                    "dfs()",
                    built.graph.traverse(from: built.vertices[s], using: OrderedDepthFirstSearch(order: .preorder).allowingTraversal { allowed[ids[$0.via]!] })
                        .vertices
                ),
                (
                    "dfs().withinDepth(\(limit), revisiting: .whenShallower)",
                    built.graph.traverse(
                        from: built.vertices[s],
                        using: .dfs().withinDepth(limit, revisiting: .whenShallower).allowingTraversal { allowed[ids[$0.via]!] }
                    )
                    .vertices
                ),
                (
                    "iterativelyDeepeningDFS()",
                    built.graph.traverse(from: built.vertices[s], using: IterativelyDeepeningDepthFirstSearch().allowingTraversal { allowed[ids[$0.via]!] })
                        .vertices
                ),
            ]
            let rejected = spec.arcs.indices.filter { !allowed[$0] }
            for (name, vertices) in runs {
                let order = vertices.map(built.id)
                verify(
                    Set(order) == Set(expected) && order.count == expected.count,
                    else: Counterexample(
                        summary: "a traversal policy does not restrict \(name) to the allowed edges",
                        call: "graph.traverse(from: v[\(s)], using: .\(name).allowingTraversal { !\(rejected).contains(e.firstIndex(of: $0.via)!) })",
                        spec: spec,
                        expected: "vertices \(expected), reachable without edges \(rejected)",
                        actual: "vertices \(order)",
                        assertion: "result.vertices.count == \(expected.count)"
                    )
                )
            }
        }
    }
}

/// One depth-first search event in spec numbering.
enum DFSRecord: CustomStringConvertible {
    case discovered(Int)
    case examined(Int)
    case edge(Int, String)
    case finished(Int)

    var description: String {
        switch self {
            case .discovered(let v): "d\(v)"
            case .examined(let v): "x\(v)"
            case .edge(let e, let kind): "\(kind == "examined" ? "e" : kind)(\(e))"
            case .finished(let v): "f\(v)"
        }
    }

    /// Replays the events against an independent DFS state and reports the first broken rule.
    static func problem(_ log: [DFSRecord], spec: GraphSpec, source: Int, adjacency: (Int) -> [Int]) -> String? {
        var replay = DFSReplay(spec: spec, source: source)
        for (index, record) in log.enumerated() {
            let next = index + 1 < log.count ? log[index + 1] : nil
            if let problem = replay.apply(record, first: index == 0, next: next) { return "event \(index + 1) (\(record)): \(problem)" }
        }
        return replay.finalProblem(log, adjacency: adjacency)
    }

    /// Preorder and postorder traversals list vertices in discovery and finish order.
    static func orderProblem(_ log: [DFSRecord], preorder: [Int], postorder: [Int]) -> String? {
        let discoveries = log.compactMap { if case .discovered(let v) = $0 { v } else { nil } }
        let finishes = log.compactMap { if case .finished(let v) = $0 { v } else { nil } }
        guard preorder == discoveries else { return "preorder \(preorder), but discoveries are \(discoveries)" }
        guard postorder == finishes else { return "postorder \(postorder), but finishes are \(finishes)" }
        return nil
    }
}

/// Depth-first search state rebuilt from events alone: discovery and finish times, the active stack,
/// and edges examined but not yet classified.
private struct DFSReplay {
    let spec: GraphSpec
    let source: Int
    var discovered: [Int: Int] = [:]
    var finished: [Int: Int] = [:]
    var stack: [Int] = []
    var pending: [Int: [Int]] = [:]
    var classified = 0
    var time = 0

    init(spec: GraphSpec, source: Int) {
        self.spec = spec
        self.source = source
    }

    mutating func apply(_ record: DFSRecord, first: Bool, next: DFSRecord?) -> String? {
        switch record {
            case .discovered(let v): return discover(v, first: first, next: next)
            case .examined: return nil
            case .edge(let e, "examined"):
                guard let top = stack.last, spec.arcs[e].source == top else { return "edge \(e) is examined outside its source's visit" }
                pending[top, default: []].append(e)
                return nil
            case .edge(let e, let kind): return classify(e, as: kind, next: next)
            case .finished(let v):
                guard stack.last == v else { return "vertex \(v) finishes while \(stack.last.map(String.init) ?? "nothing") is innermost" }
                guard pending[v, default: []].isEmpty else { return "vertex \(v) finishes with unclassified edges \(pending[v]!)" }
                time += 1
                finished[v] = time
                stack.removeLast()
                return nil
        }
    }

    private mutating func discover(_ v: Int, first: Bool, next: DFSRecord?) -> String? {
        guard discovered[v] == nil else { return "vertex \(v) is discovered twice" }
        guard !first || v == source else { return "the first discovery is not the source" }
        guard case .examined(v) = next else { return "discovery is not followed by examination" }
        time += 1
        discovered[v] = time
        stack.append(v)
        return nil
    }

    private mutating func classify(_ e: Int, as kind: String, next: DFSRecord?) -> String? {
        guard let top = stack.last, pending[top, default: []].contains(e) else {
            return "edge \(e) is not an examined, unclassified edge of the innermost vertex"
        }
        pending[top]!.removeAll { $0 == e }
        classified += 1
        let target = spec.arcs[e].target
        let expected: String
        if discovered[target] == nil {
            expected = "tree"
        } else if finished[target] == nil {
            expected = "back"
        } else {
            expected = discovered[top]! < discovered[target]! ? "forward" : "cross"
        }
        guard kind == expected else { return "edge \(e) to vertex \(target) is \(kind), expected \(expected)" }
        if kind == "tree" {
            guard case .discovered(target) = next else { return "tree edge does not discover \(target)" }
        }
        return nil
    }

    func finalProblem(_ log: [DFSRecord], adjacency: (Int) -> [Int]) -> String? {
        let hops = spec.hops(from: source)
        let reachable = Set(spec.vertices.filter { hops[$0] != nil })
        guard Set(discovered.keys) == reachable else { return "discovered \(discovered.keys.sorted()), but reachable are \(reachable.sorted())" }
        guard Set(finished.keys) == reachable else { return "finished \(finished.keys.sorted()), but reachable are \(reachable.sorted())" }
        for v in reachable.sorted() {
            let examined = log.compactMap { record -> Int? in
                if case .edge(let e, "examined") = record, spec.arcs[e].source == v { return e }
                return nil
            }
            guard examined == adjacency(v) else { return "vertex \(v) examines edges \(examined), but its outgoing edges are \(adjacency(v))" }
        }
        let total = reachable.map { adjacency($0).count }.reduce(0, +)
        guard classified == total else { return "\(classified) of \(total) examined edges are classified" }
        return nil
    }
}
