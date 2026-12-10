#if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
    import Graphs
    import PropertyBased
    import Testing

    /// One mutation of a `BipartiteAdjacencyList`. Vertex and edge numbers count every vertex or edge
    /// ever added, so steps can refer to removed ones.
    enum BipartiteStep: Hashable, Sendable, CustomTestStringConvertible {
        case addVertex(left: Bool)
        case addEdge(Int, Int)
        case removeEdge(Int)
        case removeVertex(Int)
        case move(Int, left: Bool)

        var testDescription: String {
            switch self {
                case .addVertex(let left): "+v(\(left ? "left" : "right"))"
                case .addEdge(let a, let b): "+e(\(a),\(b))"
                case .removeEdge(let a): "-e(\(a))"
                case .removeVertex(let a): "-v(\(a))"
                case .move(let a, let left): "move(\(a),\(left ? "left" : "right"))"
            }
        }

        /// Up to 30 steps, mostly additions so graphs grow before they shrink.
        static var sequences: Generator<[BipartiteStep], some SendableSequenceType> {
            zip(Replay.probe, zip(Gen.int(in: 0 ... 11), Gen.int(in: 0 ... 15), Gen.int(in: 0 ... 15)).array(of: 0 ... 30))
                .map { _, raw in
                    raw.map { kind, a, b in
                        switch kind {
                            case 0 ... 3: .addVertex(left: b % 2 == 0)
                            case 4 ... 7: .addEdge(a, b)
                            case 8: .removeEdge(a)
                            case 9: .removeVertex(a)
                            default: .move(a, left: b % 2 == 0)
                        }
                    }
                }
        }
    }

    /// Stateful, model-based test of `BipartiteAdjacencyList`: every edge joins the two partitions, the
    /// partitions split exactly the live vertices, and the graph matches a reference model after every step.
    ///
    /// The model refuses edges inside one partition or touching a removed vertex, ignores steps on removed
    /// vertices and edges, and removes a vertex's edges when it moves to the other partition, since each of
    /// them would join two vertices of the same partition.
    @Suite(.replaySeed)
    struct BipartiteModelProperties {
        @Test func bipartiteAdjacencyListKeepsEdgesBetweenPartitions() async {
            await propertyCheck(count: iterations, input: BipartiteStep.sequences) { steps in
                var graph = BipartiteAdjacencyList()
                var vertices: [BipartiteAdjacencyList.VertexDescriptor] = []
                var edges: [BipartiteAdjacencyList.EdgeDescriptor?] = []
                var side: [Int: BipartitePartition] = [:]
                var live: [Int: (source: Int, target: Int)] = [:]
                var code: [String] = []
                var done: [String] = []
                for step in steps {
                    switch step {
                        case .addVertex(let isLeft):
                            let partition: BipartitePartition = isLeft ? .left : .right
                            code.append("let v\(vertices.count) = graph.addVertex(to: .\(partition))")
                            done.append("+v\(vertices.count)(\(partition))")
                            side[vertices.count] = partition
                            vertices.append(graph.addVertex(to: partition))
                        case .addEdge(let a, let b):
                            guard !vertices.isEmpty else { continue }
                            let (s, t) = (a % vertices.count, b % vertices.count)
                            code.append("let e\(edges.count) = graph.addEdge(from: v\(s), to: v\(t))")
                            done.append("+e\(edges.count)(v\(s)→v\(t))")
                            let edge = graph.addEdge(from: vertices[s], to: vertices[t])
                            if let sourceSide = side[s], let targetSide = side[t], sourceSide != targetSide { live[edges.count] = (s, t) }
                            edges.append(edge)
                        case .removeEdge(let a):
                            guard !edges.isEmpty, let edge = edges[a % edges.count], live[a % edges.count] != nil else { continue }
                            code.append("graph.remove(edge: e\(a % edges.count)!)")
                            done.append("-e\(a % edges.count)")
                            graph.remove(edge: edge)
                            live[a % edges.count] = nil
                        case .removeVertex(let a):
                            guard !vertices.isEmpty, side[a % vertices.count] != nil else { continue }
                            let v = a % vertices.count
                            code.append("graph.remove(vertex: v\(v))")
                            done.append("-v\(v)")
                            graph.remove(vertex: vertices[v])
                            side[v] = nil
                            live = live.filter { $0.value.source != v && $0.value.target != v }
                        case .move(let a, let isLeft):
                            guard !vertices.isEmpty else { continue }
                            let partition: BipartitePartition = isLeft ? .left : .right
                            let v = a % vertices.count
                            code.append("graph.move(vertex: v\(v), to: .\(partition))")
                            done.append("move(v\(v), \(partition))")
                            graph.move(vertex: vertices[v], to: partition)
                            if let current = side[v], current != partition {
                                side[v] = partition
                                live = live.filter { $0.value.source != v && $0.value.target != v }
                            }
                    }
                    guard let problem = Self.problem(graph, vertices, side, live) else { continue }
                    Issue.record(
                        Comment(
                            rawValue: Counterexample(
                                summary: "BipartiteAdjacencyList \(problem.summary) after \(done.last ?? step.testDescription)",
                                representation: "BipartiteAdjacencyList",
                                call: problem.call,
                                spec: GraphSpec(vertexCount: 0, arcs: []),
                                expected: problem.expected,
                                actual: problem.actual,
                                assertion: problem.assertion,
                                input: "steps " + done.joined(separator: " "),
                                setup: ["var graph = BipartiteAdjacencyList()"] + code
                            ).report
                        )
                    )
                    return
                }
            }
        }

        private struct Problem {
            let summary: String
            let call: String
            let expected: String
            let actual: String
            let assertion: String
        }

        private static func problem(
            _ graph: BipartiteAdjacencyList,
            _ vertices: [BipartiteAdjacencyList.VertexDescriptor],
            _ side: [Int: BipartitePartition],
            _ live: [Int: (source: Int, target: Int)]
        ) -> Problem? {
            let number = Dictionary(uniqueKeysWithValues: vertices.enumerated().map { ($1, $0) })
            func name(_ v: BipartiteAdjacencyList.VertexDescriptor?) -> String { v.flatMap { number[$0] }.map { "v\($0)" } ?? "?" }
            let crossing = graph.edges().filter { edge in
                let ends = [graph.source(of: edge), graph.destination(of: edge)].map { $0.flatMap(graph.partition(of:)) }
                return ends[0] == nil || ends[0] == ends[1]
            }
            if !crossing.isEmpty {
                let listed = crossing.map { "\(name(graph.source(of: $0))) → \(name(graph.destination(of: $0)))" }
                return Problem(
                    summary: "has an edge inside one partition",
                    call: "graph.edges().filter { graph.partition(of: graph.source(of: $0)!) == graph.partition(of: graph.destination(of: $0)!) }",
                    expected: "every edge joins the left and the right partition",
                    actual: "edges " + listed.joined(separator: ", ") + " join vertices of the same partition",
                    assertion: "result.isEmpty"
                )
            }
            let left = graph.leftPartition().map(name).sorted()
            let right = graph.rightPartition().map(name).sorted()
            let expectedLeft = side.filter { $0.value == .left }.keys.map { "v\($0)" }.sorted()
            let expectedRight = side.filter { $0.value == .right }.keys.map { "v\($0)" }.sorted()
            if left != expectedLeft || right != expectedRight || graph.vertexCount != side.count {
                return Problem(
                    summary: "partitions do not split its vertices",
                    call: "(graph.leftPartition(), graph.rightPartition())",
                    expected: "left \(expectedLeft), right \(expectedRight)",
                    actual: "left \(left), right \(right), \(graph.vertexCount) vertices",
                    assertion: "result.0.count + result.1.count == graph.vertexCount"
                )
            }
            let actualEdges = graph.edges().map { "\(name(graph.source(of: $0))) → \(name(graph.destination(of: $0)))" }.sorted()
            let expectedEdges = live.values.map { "v\($0.source) → v\($0.target)" }.sorted()
            if actualEdges != expectedEdges {
                return Problem(
                    summary: "edges differ from the model",
                    call: "graph.edges().map { (graph.source(of: $0)!, graph.destination(of: $0)!) }",
                    expected: "edges \(expectedEdges)",
                    actual: "edges \(actualEdges)",
                    assertion: "result.count == \(expectedEdges.count)"
                )
            }
            return nil
        }
    }
#endif
