#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import PropertyBased
    import Testing

    /// Vertex orderings against the searches they document.
    @Suite(.replaySeed)
    struct OrderingProperties {
        /// Read backward, a Reverse Cuthill–McKee ordering is a breadth-first search of each connected component
        /// that starts from a vertex of minimum degree and enqueues neighbors in order of increasing degree, as
        /// the algorithm documents. Edges count in both directions, so a directed graph, its undirected view and
        /// the same edges stored in both directions all meet this.
        @Test func reverseCuthillMcKeeSearchesFromMinimumDegreeVertices() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { generated in
                let undirected = generated.symmetric
                let directed = Built(generated)
                let symmetric = Built(undirected)
                let bandwidthOrders = [
                    (
                        "graph.orderVertices(using: .reverseCuthillMcKee()).orderedVertices", generated,
                        directed.graph.orderVertices(using: .reverseCuthillMcKee()).orderedVertices.map(directed.id)
                    ),
                    (
                        "graph.undirected().orderVertices(using: .reverseCuthillMcKee()).orderedVertices", generated,
                        directed.graph.undirected().orderVertices(using: .reverseCuthillMcKee()).orderedVertices.map(directed.id)
                    ),
                    (
                        "graph.orderVertices(using: .reverseCuthillMcKee()).orderedVertices", undirected,
                        symmetric.graph.orderVertices(using: .reverseCuthillMcKee()).orderedVertices.map(symmetric.id)
                    ),
                ]
                for (call, spec, result) in bandwidthOrders {
                    guard let problem = undirected.cuthillMcKeeProblem(Array(result.reversed())) else { continue }
                    verify(
                        false,
                        else: Counterexample(
                            summary: "Reverse Cuthill–McKee " + problem.summary,
                            call: call,
                            spec: spec,
                            expected: problem.expected,
                            actual: "[" + result.map { "v[\($0)]" }.joined(separator: ", ") + "]",
                            assertion: problem.assertion
                        )
                    )
                }
            }
        }

        /// On a directed graph, smallest-last ordering removes, at each step, a vertex of minimum degree among
        /// the vertices not yet removed, counting incoming and outgoing edges with a loop twice, and places it
        /// last. `smallestLastOrderingRemovesMinimumDegreeVertices` checks the undirected view, which counts
        /// neighbors through outgoing edges only.
        @Test func smallestLastOnDirectedGraphsRemovesAMinimumDegreeVertex() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let order = built.graph.orderVertices(using: .smallestLastVertex()).orderedVertices.map(built.id)
                var remaining = Set(spec.vertices)
                var problem: String?
                if order.sorted() != Array(spec.vertices) {
                    problem = "the result is not a permutation of the vertices"
                }
                for vertex in order.reversed() where problem == nil {
                    let degree = { (w: Int) in
                        spec.arcs.filter { remaining.contains($0.source) && remaining.contains($0.target) }
                            .reduce(0) { $0 + ($1.source == w ? 1 : 0) + ($1.target == w ? 1 : 0) }
                    }
                    let smallest = remaining.map(degree).min()!
                    if degree(vertex) != smallest {
                        let sorted = remaining.sorted()
                        problem =
                            "v[\(vertex)] has degree \(degree(vertex)) among \(sorted), where v[\(sorted.first { degree($0) == smallest }!)] has \(smallest)"
                    }
                    remaining.remove(vertex)
                }
                verify(
                    problem == nil,
                    else: Counterexample(
                        summary: "smallest-last ordering does not remove a minimum-degree vertex at each step",
                        call: "graph.orderVertices(using: .smallestLastVertex()).orderedVertices",
                        spec: spec,
                        expected: "each vertex, read from the end, of minimum degree among those before it",
                        actual: "order \(order); \(problem ?? "")"
                    )
                )
            }
        }
    }

    extension GraphSpec {
        /// Targets of the arcs out of `v`.
        func successors(of v: Int) -> Set<Int> { Set(arcs.filter { $0.source == v }.map(\.target)) }

        /// Why `order` is not a Cuthill–McKee order of this symmetric graph, or nil when it is one. Assertions
        /// refer to `result`, the reversed order that the library returns.
        func cuthillMcKeeProblem(_ order: [Int]) -> (summary: String, expected: String, assertion: String?)? {
            guard order.sorted() == Array(vertices) else {
                return ("does not list every vertex once", "each vertex once", "result.count == \(vertexCount) && Set(result).count == \(vertexCount)")
            }
            let position = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
            let degree = { (v: Int) in successors(of: v).count }
            let name = { (v: Int) in "v[\(v)]" }
            let before = { (first: Int, second: Int) in "result.firstIndex(of: v[\(first)])! > result.firstIndex(of: v[\(second)])!" }
            var start = 0
            while start < order.count {
                var component: Set<Int> = [order[start]]
                var frontier = [order[start]]
                while let v = frontier.popLast() {
                    for w in successors(of: v) where component.insert(w).inserted { frontier.append(w) }
                }
                let end = start + component.count
                guard end <= order.count, Set(order[start ..< end]) == component else {
                    let members = component.sorted().map(name).joined(separator: ", ")
                    return ("splits the component of \(name(order[start]))", "its vertices \(members) together", nil)
                }
                let minimum = component.map(degree).min()!
                guard degree(order[start]) == minimum else {
                    let starts = component.filter { degree($0) == minimum }.sorted().map(name)
                    return (
                        "starts the component of \(name(order[start])) at a vertex of degree \(degree(order[start]))",
                        "a start of minimum degree \(minimum), one of \(starts.joined(separator: ", "))",
                        "[\(starts.joined(separator: ", "))].contains(result[\(order.count - 1 - start)])"
                    )
                }
                var lastParent = start
                var lastDegree = 0
                for p in start + 1 ..< end {
                    let v = order[p]
                    let parent = successors(of: v).map { position[$0]! }.min()!
                    if parent > p {
                        return ("visits \(name(v)) before all its neighbors", "a neighbor of \(name(v)) before it", before(order[parent], v))
                    }
                    if parent < lastParent {
                        return (
                            "visits \(name(v)), a neighbor of \(name(order[parent])), after \(name(order[p - 1])), which only later vertices reach",
                            "breadth-first order: \(name(v)) before \(name(order[p - 1]))",
                            before(v, order[p - 1])
                        )
                    }
                    if parent == lastParent && degree(v) < lastDegree {
                        return (
                            "enqueues \(name(order[p - 1])) of degree \(lastDegree) before \(name(v)) of degree \(degree(v))",
                            "neighbors of \(name(order[parent])) in order of increasing degree",
                            before(v, order[p - 1])
                        )
                    }
                    lastParent = parent
                    lastDegree = degree(v)
                }
                start = end
            }
            return nil
        }
    }
#endif
