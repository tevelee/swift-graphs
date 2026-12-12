#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    import Graphs
    import PropertyBased
    import Testing

    /// Random graph generators on generated sizes, parameters and random-number streams. A stream
    /// starts with a short list of values, so a report rebuilds the exact graph.
    @Suite(.replaySeed)
    struct GenerationProperties {
        /// Each pair of new vertices is joined at most once, without self-loops. Probability 0 adds no
        /// edge and probability 1 adds every pair.
        @Test func erdosRenyiJoinsPairsByTheirProbability() async {
            let sizes = Gen.int(in: 0 ... 7)
            await propertyCheck(count: iterations, input: sizes, RandomStream.probabilities, RandomStream.values) { n, p, values in
                var rng = ScriptedRandomNumberGenerator(values: values)
                var graph = AdjacencyList()
                ErdosRenyi<AdjacencyList>(edgeProbability: p).appendRandomGraph(into: &graph, vertexCount: n, using: &rng)
                let every = Set((0 ..< n).flatMap { i in (i + 1 ..< n).map { [i, $0] } })
                let generated = GeneratedGraph(make: "ErdosRenyi<AdjacencyList>(edgeProbability: \(p))", vertexCount: n, values: values, graph: graph)
                generated.verify(expected: p == 0 ? [] : p == 1 ? every : nil)
            }
        }

        /// The ring lattice joins each vertex to the `averageDegree / 2` nearest vertices on each side,
        /// or to every vertex when there are fewer. Rewiring moves edges without adding self-loops or
        /// repeated pairs, so the edge count stays that of the lattice.
        @Test func wattsStrogatzRewiresASimpleRingLattice() async {
            let sizes = Gen.int(in: 0 ... 9)
            let degrees = Gen.int(in: 0 ... 20).map { Double($0) / 2 }
            await propertyCheck(count: iterations, input: sizes, degrees, RandomStream.probabilities, RandomStream.values) { n, degree, p, values in
                var rng = ScriptedRandomNumberGenerator(values: values)
                var graph = AdjacencyList()
                let algorithm = WattsStrogatz<AdjacencyList>(averageDegree: degree, rewiringProbability: p)
                algorithm.appendRandomGraph(into: &graph, vertexCount: n, using: &rng)
                let lattice = Self.ringLattice(vertexCount: n, neighborsOnEachSide: Int(degree) / 2)
                let make = "WattsStrogatz<AdjacencyList>(averageDegree: \(degree), rewiringProbability: \(p))"
                let generated = GeneratedGraph(make: make, vertexCount: n, values: values, graph: graph)
                generated.verify(expected: p == 0 ? lattice : nil, edgeCount: lattice.count)
            }
        }

        /// Vertex `i` attaches to `min(i, averageDegree)` distinct earlier vertices, at least one.
        @Test func barabasiAlbertAttachesEachVertexToDistinctEarlierVertices() async {
            let sizes = Gen.int(in: 0 ... 12)
            let degrees = Gen.int(in: 0 ... 16).map { Double($0) / 2 }
            await propertyCheck(count: iterations, input: sizes, degrees, RandomStream.values) { n, degree, values in
                var rng = ScriptedRandomNumberGenerator(values: values)
                var graph = AdjacencyList()
                BarabasiAlbert<AdjacencyList>(averageDegree: degree).appendRandomGraph(into: &graph, vertexCount: n, using: &rng)
                let generated = GeneratedGraph(make: "BarabasiAlbert<AdjacencyList>(averageDegree: \(degree))", vertexCount: n, values: values, graph: graph)
                guard generated.verify(expected: nil) else { return }
                let perVertex = max(1, Int(degree))
                let attachments = (0 ..< n).map { i in generated.pairs.filter { $0[1] == i }.count }
                let wanted = (0 ..< n).map { min($0, perVertex) }
                verify(
                    attachments == wanted,
                    else: generated.counterexample(
                        summary: "BarabasiAlbert attaches vertices to \(attachments) earlier vertices, not \(wanted)",
                        call: "(0 ..< \(n)).map { i in pairs.filter { $0[1] == i }.count }",
                        expected: "\(wanted)",
                        actual: "\(attachments)",
                        assertion: "result == \(wanted)"
                    )
                )
            }
        }

        /// The pairs a ring lattice joins, as sorted vertex positions.
        static func ringLattice(vertexCount n: Int, neighborsOnEachSide k: Int) -> Set<[Int]> {
            var pairs = Set<[Int]>()
            for i in 0 ..< n {
                for j in stride(from: 1, through: k, by: 1) where (i + j) % n != i {
                    pairs.insert([i, (i + j) % n].sorted())
                }
            }
            return pairs
        }
    }

    /// Returns `values`, then continues with SplitMix64, so rejection sampling cannot retry forever.
    struct ScriptedRandomNumberGenerator: RandomNumberGenerator {
        static let swift = [
            "struct Script: RandomNumberGenerator {",
            "    var values: [UInt64]",
            "    var state: UInt64 = 0",
            "    mutating func next() -> UInt64 {",
            "        if !values.isEmpty { return values.removeFirst() }",
            "        state &+= 0x9E37_79B9_7F4A_7C15",
            "        var z = (state ^ (state >> 30)) &* 0xBF58_476D_1CE4_E5B9",
            "        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB",
            "        return z ^ (z >> 31)",
            "    }",
            "}",
        ]

        var values: [UInt64]
        var state: UInt64 = 0

        mutating func next() -> UInt64 {
            if !values.isEmpty { return values.removeFirst() }
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = (state ^ (state >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    enum RandomStream {
        /// Up to 24 values, a quarter each `0` and `UInt64.max`, which closed ranges and rejection
        /// sampling treat specially.
        static var values: Generator<[UInt64], some SendableSequenceType> {
            zip(Replay.probe, zip(Gen.int(in: 0 ... 3), Gen.uint64(in: 0 ... .max)).array(of: 0 ... 24))
                .map { _, raw in raw.map { kind, value in kind == 1 ? .max : kind == 2 ? 0 : value } }
        }

        /// A third each 0, 1 and a value between.
        static var probabilities: Generator<Double, some SendableSequenceType> {
            zip(Gen.int(in: 0 ... 2), Gen.double(in: 0 ... 1)).map { kind, value in kind == 0 ? 0 : kind == 1 ? 1 : value }
        }
    }

    /// A generated graph with the call that made it.
    struct GeneratedGraph {
        let make: String
        let vertexCount: Int
        let values: [UInt64]
        let graph: AdjacencyList

        /// Swift that maps descriptors to vertex positions in the regression test.
        static let indexing = "let index = Dictionary(uniqueKeysWithValues: graph.vertices().enumerated().map { ($1, $0) })"
        static let pairsCall = "graph.edges().map { [index[graph.source(of: $0)!]!, index[graph.destination(of: $0)!]!].sorted() }"

        /// The edges as sorted pairs of vertex positions, in edge order.
        var pairs: [[Int]] {
            let index = Dictionary(uniqueKeysWithValues: graph.vertices().enumerated().map { ($1, $0) })
            return graph.edges().map { [index[graph.source(of: $0)!]!, index[graph.destination(of: $0)!]!].sorted() }
        }

        /// Records an issue unless the graph has `vertexCount` vertices, no self-loop, no pair twice,
        /// `edgeCount` edges when given, and exactly the `expected` pairs when given.
        @discardableResult
        func verify(expected: Set<[Int]>?, edgeCount: Int? = nil, sourceLocation: SourceLocation = #_sourceLocation) -> Bool {
            let type = String(make.prefix { $0 != "<" })
            let pairs = pairs
            if graph.vertexCount != vertexCount {
                record(
                    counterexample(
                        summary: "\(type) adds \(graph.vertexCount) vertices, not \(vertexCount)",
                        call: "graph.vertexCount",
                        expected: "\(vertexCount)",
                        actual: "\(graph.vertexCount)",
                        assertion: "result == \(vertexCount)"
                    ),
                    sourceLocation
                )
                return false
            }
            let loop = pairs.first { $0[0] == $0[1] }
            let repeated = pairs.indices.first { pairs[..<$0].contains(pairs[$0]) }.map { pairs[$0] }
            if let problem = loop.map({ "a self-loop at \($0[0])" }) ?? repeated.map({ "\($0[0])–\($0[1]) twice" }) {
                record(
                    counterexample(
                        summary: "\(type) joins \(problem)",
                        call: "pairs",
                        expected: "no self-loop and no pair twice",
                        actual: Self.listing(pairs),
                        assertion: "Set(result).count == result.count && result.allSatisfy { $0[0] != $0[1] }"
                    ),
                    sourceLocation
                )
                return false
            }
            if let edgeCount, pairs.count != edgeCount {
                record(
                    counterexample(
                        summary: "\(type) adds \(pairs.count) edges, not \(edgeCount)",
                        call: "graph.edgeCount",
                        expected: "\(edgeCount)",
                        actual: "\(pairs.count): \(Self.listing(pairs))",
                        assertion: "result == \(edgeCount)"
                    ),
                    sourceLocation
                )
                return false
            }
            if let expected, Set(pairs) != expected {
                let literal = "[" + expected.sorted { $0.lexicographicallyPrecedes($1) }.map { "\($0)" }.joined(separator: ", ") + "]"
                record(
                    counterexample(
                        summary: "\(type) joins \(Self.listing(pairs.sorted { $0.lexicographicallyPrecedes($1) })), not the expected pairs",
                        call: "Set(pairs)",
                        expected: Self.listing(expected.sorted { $0.lexicographicallyPrecedes($1) }),
                        actual: Self.listing(pairs.sorted { $0.lexicographicallyPrecedes($1) }),
                        assertion: "result == \(literal)"
                    ),
                    sourceLocation
                )
                return false
            }
            return true
        }

        /// A report whose regression test replays the stream and builds `graph` and `pairs`.
        func counterexample(summary: String, call: String, expected: String, actual: String, assertion: String) -> Counterexample {
            Counterexample(
                summary: summary,
                call: call,
                spec: GraphSpec(vertexCount: 0, arcs: []),
                expected: expected,
                actual: actual,
                assertion: assertion,
                input: "\(make), vertexCount \(vertexCount), random values \(values), then SplitMix64 from 0",
                setup: ScriptedRandomNumberGenerator.swift + [
                    "var rng = Script(values: \(values))",
                    "var graph = AdjacencyList()",
                    "\(make).appendRandomGraph(into: &graph, vertexCount: \(vertexCount), using: &rng)",
                ],
                steps: call.contains("pairs") ? [Self.indexing, "let pairs = \(Self.pairsCall)"] : []
            )
        }

        private func record(_ counterexample: Counterexample, _ sourceLocation: SourceLocation) {
            Issue.record(Comment(rawValue: counterexample.report), sourceLocation: sourceLocation)
        }

        static func listing(_ pairs: [[Int]]) -> String {
            pairs.isEmpty ? "no edges" : pairs.map { "\($0[0])–\($0[1])" }.joined(separator: ", ")
        }
    }
#endif
