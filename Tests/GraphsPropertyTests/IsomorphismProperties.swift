#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    import Graphs
    import PropertyBased
    import Testing

    /// Isomorphism answers checked against an independent search, on pairs that are hard to tell apart.
    ///
    /// The second graph is a relabeled copy of the first with up to two degree-preserving swaps: arcs
    /// `a → b` and `c → d` become `a → d` and `c → b`. Every vertex keeps its in- and out-degree, so
    /// degree counts alone cannot separate the pair, yet many swaps change the graph.
    @Suite(.replaySeed)
    struct IsomorphismProperties {
        static let strategies: [(name: String, call: String)] = [
            ("VF2", ".vf2()"), ("Weisfeiler–Lehman", ".weisfeilerLehman()"), ("enhanced Weisfeiler–Lehman", ".enhancedWeisfeilerLehman()"),
        ]

        @Test func isomorphismAnswersMatchExhaustiveSearch() async {
            let swaps = zip(Gen.int(in: 0 ... 99), Gen.int(in: 0 ... 99)).array(of: 0 ... 2)
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 12), GraphGen.keys, swaps) { spec, keys, swaps in
                let other = spec.relabeled(permutation(keys, count: spec.vertexCount)).swappingTargets(swaps)
                let expected = spec.isomorphism(to: other)
                let a = Built(spec)
                let b = Built(other)
                for (index, strategy) in Self.strategies.enumerated() {
                    let found: [Built.Vertex: Built.Vertex]?
                    let answer: Bool
                    switch index {
                        case 0:
                            found = a.graph.findIsomorphism(to: b.graph, using: .vf2())
                            answer = a.graph.isIsomorphic(to: b.graph, using: .vf2())
                        case 1:
                            found = a.graph.findIsomorphism(to: b.graph, using: .weisfeilerLehman())
                            answer = a.graph.isIsomorphic(to: b.graph, using: .weisfeilerLehman())
                        default:
                            found = a.graph.findIsomorphism(to: b.graph, using: .enhancedWeisfeilerLehman())
                            answer = a.graph.isIsomorphic(to: b.graph, using: .enhancedWeisfeilerLehman())
                    }
                    let image = found.map { mapping in a.vertices.map { mapping[$0].map(b.id) ?? -1 } }
                    let valid = image.map { $0.sorted() == Array(spec.vertices) && spec.arcCodes(under: $0) == other.arcCodes() }
                    let expectedText = expected.map { "isomorphic, for example by \($0)" } ?? "not isomorphic"
                    let setup =
                        ["var graph = AdjacencyList()", "let v = (0 ..< \(spec.vertexCount)).map { _ in graph.addVertex() }"]
                        + spec.arcs.map { "graph.addEdge(from: v[\($0.source)], to: v[\($0.target)])" }
                        + ["var other = AdjacencyList()", "let w = (0 ..< \(other.vertexCount)).map { _ in other.addVertex() }"]
                        + other.arcs.map { "other.addEdge(from: w[\($0.source)], to: w[\($0.target)])" }
                    verify(
                        (found != nil) == (expected != nil) && answer == (expected != nil) && valid != false,
                        else: Counterexample(
                            summary: "\(strategy.name) answers isomorphism wrongly",
                            call: "graph.findIsomorphism(to: other, using: \(strategy.call))",
                            spec: spec,
                            expected: expectedText,
                            actual: "isIsomorphic \(answer), mapping "
                                + (image.map { "\($0)\(valid == true ? "" : ", which does not map arcs onto arcs")" } ?? "nil"),
                            assertion: expected == nil ? "result == nil" : "result != nil",
                            input: "graph \(spec.listing); other \(other.listing)",
                            setup: setup
                        )
                    )
                }
            }
        }
    }

    extension GraphSpec {
        /// Applies degree-preserving swaps: arcs `i` and `j` exchange their targets.
        func swappingTargets(_ swaps: [(Int, Int)]) -> GraphSpec {
            guard arcs.count > 1 else { return self }
            var result = self
            for (i, j) in swaps {
                let (x, y) = (i % arcs.count, j % arcs.count)
                let target = result.arcs[x].target
                result.arcs[x].target = result.arcs[y].target
                result.arcs[y].target = target
            }
            return result
        }

        /// A vertex mapping onto `other` that maps arcs onto arcs with multiplicity, found by backtracking
        /// over vertices with the same in-degree, out-degree and loop count, or `nil` if there is none.
        func isomorphism(to other: GraphSpec) -> [Int]? {
            guard vertexCount == other.vertexCount, arcs.count == other.arcs.count else { return nil }
            let n = vertexCount
            func counts(_ spec: GraphSpec) -> [[Int]] {
                var matrix = Array(repeating: Array(repeating: 0, count: n), count: n)
                for arc in spec.arcs { matrix[arc.source][arc.target] += 1 }
                return matrix
            }
            let mine = counts(self)
            let theirs = counts(other)
            func signature(_ m: [[Int]], _ v: Int) -> [Int] { [m[v].reduce(0, +), m.map { $0[v] }.reduce(0, +), m[v][v]] }
            var mapping = Array(repeating: -1, count: n)
            var used = Array(repeating: false, count: n)
            func extend(_ v: Int) -> Bool {
                guard v < n else { return true }
                for w in 0 ..< n where !used[w] && signature(mine, v) == signature(theirs, w) {
                    let fits = (0 ..< v).allSatisfy { u in
                        mine[u][v] == theirs[mapping[u]][w] && mine[v][u] == theirs[w][mapping[u]]
                    }
                    guard fits, mine[v][v] == theirs[w][w] else { continue }
                    mapping[v] = w
                    used[w] = true
                    if extend(v + 1) { return true }
                    used[w] = false
                }
                mapping[v] = -1
                return false
            }
            return extend(0) ? mapping : nil
        }
    }
#endif
