#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import PropertyBased
    import Testing

    /// Vertex orderings against the searches they document.
    @Suite(.replaySeed)
    struct OrderingProperties {
        /// Read backward, a Reverse Cuthill–McKee ordering is a breadth-first search of each connected component
        /// that starts from a vertex of minimum degree and enqueues neighbors in order of increasing degree, as
        /// the algorithm documents. Graphs are undirected: each edge is a pair of opposite arcs.
        @Test func reverseCuthillMcKeeSearchesFromMinimumDegreeVertices() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(loops: false, parallel: false)) { generated in
                let spec = generated.symmetric
                let built = Built(spec)
                let result = built.graph.orderVerticesForBandwidthReduction().orderedVertices.map(built.id)
                guard let problem = spec.cuthillMcKeeProblem(Array(result.reversed())) else { return }
                verify(
                    false,
                    else: Counterexample(
                        summary: "Reverse Cuthill–McKee " + problem.summary,
                        call: "graph.orderVerticesForBandwidthReduction().orderedVertices",
                        spec: spec,
                        expected: problem.expected,
                        actual: "[" + result.map { "v[\($0)]" }.joined(separator: ", ") + "]",
                        assertion: problem.assertion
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
