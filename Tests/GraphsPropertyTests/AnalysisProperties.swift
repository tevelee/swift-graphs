import Graphs
import PropertyBased
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Coloring and centrality results checked against their defining conditions.
    @Suite(.replaySeed)
    struct AnalysisProperties {

        @Test func coloringStrategiesProduceProperColorings() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(loops: false)) { spec in
                let built = Built(spec)
                let colorings = [
                    ("greedy", built.graph.colorGraph(using: .greedy())),
                    ("DSatur", built.graph.colorGraph(using: .dsatur())),
                    ("Welsh–Powell", built.graph.colorGraph(using: .welshPowell())),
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
                        order = SmallestLastVertexOrderingAlgorithm<AdjacencyList>().orderVertices(in: built.graph)
                        coloring = built.graph.colorGraph(using: .sequential(orderUsing: .smallestLastVertex()))
                    case 1:
                        name = ".reverseCuthillMcKee()"
                        order = ReverseCuthillMcKeeOrderingAlgorithm<AdjacencyList>().orderVertices(in: built.graph)
                        coloring = built.graph.colorGraph(using: .sequential(orderUsing: .reverseCuthillMcKee()))
                    case 2:
                        name = ".smallestLastVertex().observing { _ in }"
                        order = SmallestLastVertexOrderingAlgorithm<AdjacencyList>().orderVertices(in: built.graph)
                        coloring = built.graph.colorGraph(using: .sequential(orderUsing: .smallestLastVertex().observing { _ in }))
                    default:
                        name = "ReversedOrdering()"
                        order = built.graph.vertices().reversed()
                        coloring = built.graph.colorGraph(using: .sequential(orderUsing: ReversedOrdering()))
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
                        call: "graph.colorGraph(using: .sequential(orderUsing: \(name)))",
                        spec: spec,
                        expected: "colors by vertex \(list(expected)), along order \(order.map(built.id))",
                        actual: "colors by vertex \(list(actual)), isProper \(coloring.isProper)",
                        assertion: "v.map(result.color(for:)) == \(list(expected))",
                        steps: kind == 3
                            ? [
                                "struct ReversedOrdering: VertexOrderingAlgorithm {",
                                "    enum Event {}",
                                "    func orderVertices(",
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
        func orderVertices(in graph: AdjacencyList, observation: AlgorithmObservation<Event>?) -> [AdjacencyList.VertexDescriptor] {
            graph.vertices().reversed()
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// Isomorphism, clique and Eulerian results checked against relabeling and exhaustive enumeration.
    @Suite(.replaySeed)
    struct AdvancedProperties {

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

        @Test func bronKerboschListsEveryMaximalClique() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let cliques = undirected.findCliques().cliques.map { Set($0.map(built.id)) }
                #expect(cliques.count == Set(cliques).count, "no clique is listed twice")
                #expect(Set(cliques) == spec.maximalCliques)
            }
        }

        /// A trail through every edge exists exactly when the edges are connected and the degree balance allows it.
        @Test func eulerianTrailsExistExactlyWhenDegreesBalance() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 9)) { spec in
                let built = Built(spec)
                let active = spec.vertices.filter { !spec.neighbors($0).isEmpty }
                let delta = active.map { v in spec.arcs.filter { $0.source == v }.count - spec.arcs.filter { $0.target == v }.count }
                let connected = active.first.map { first in spec.weakComponents.first { $0.contains(first) }!.isSuperset(of: active) } ?? true
                for closed in [false, true] {
                    let exists = connected && (delta.allSatisfy { $0 == 0 } || (!closed && delta.filter { $0 != 0 }.sorted() == [-1, 1]))
                    let path = closed ? built.graph.eulerianCycle() : built.graph.eulerianPath()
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
